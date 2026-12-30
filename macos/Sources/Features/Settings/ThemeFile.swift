import AppKit
import SwiftUI

/// A theme read from its JSON file: one of yours, or one bundled with Termi.
struct ThemeFile: Identifiable, Equatable {
    let name: String
    let background: NSColor
    let foreground: NSColor
    /// The 16 ANSI colours; missing entries fall back to the foreground.
    let palette: [NSColor]
    /// True for a theme from one of the user's theme folders.
    var custom = false

    var id: String { name }

    /// Dark when the background's luminance is below the midpoint.
    var isDark: Bool {
        guard let rgb = background.usingColorSpace(.sRGB) else { return true }
        let luminance = 0.2126 * rgb.redComponent + 0.7152 * rgb.greenComponent + 0.0722 * rgb.blueComponent
        return luminance < 0.5
    }

    /// Your themes folder, next to settings.json. The engine looks here first. It uses
    /// `build_config.bundle_id`, not the app's (the debug app is com.faran52.termi.debug).
    static var userFolder: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support
            .appendingPathComponent("com.faran52.termi")
            .appendingPathComponent("themes")
    }

    /// The folders the engine searches, in its order (see src/config/theme.zig `Location`):
    /// Application Support, then the XDG config dir, then the bundled themes.
    private static var folders: [(URL, custom: Bool)] {
        let env = ProcessInfo.processInfo.environment
        let xdg = env["XDG_CONFIG_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config")
        var result = [(userFolder, custom: true), (xdg.appendingPathComponent("termi/themes"), custom: true)]
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("termi/themes") {
            result.append((bundled, custom: false))
        }
        return result
    }

    /// Every theme, sorted by name. A name found in an earlier folder hides later ones, as in the engine.
    /// Read again by `reload()` when the Themes page appears, so new files show up.
    @MainActor private(set) static var all: [Self] = loadAll()

    @MainActor static func reload() { all = loadAll() }

    private static func loadAll() -> [Self] {
        var seen = Set<String>()
        var result: [Self] = []
        for (dir, custom) in folders {
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            for url in files where url.pathExtension.lowercased() == "json" {
                guard var theme = load(url), seen.insert(theme.name.lowercased()).inserted else { continue }
                theme.custom = custom
                result.append(theme)
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    @MainActor static func named(_ name: String) -> Self? {
        all.first { $0.name == name }
    }

    /// The theme of the other brightness that best matches `name` (most words in common,
    /// ignoring "Dark" and "Light"), else the GitHub pair.
    @MainActor static func counterpart(of name: String, dark: Bool) -> String {
        let ignored: Set<String> = ["Dark", "Light"]
        let words = Set(name.split(separator: " ").map(String.init)).subtracting(ignored)
        let best = all
            .filter { $0.isDark == dark }
            .map { ($0.name, Set($0.name.split(separator: " ").map(String.init)).intersection(words).count) }
            .filter { $0.1 > 0 }
            .max { $0.1 < $1.1 }
        return best?.0 ?? (dark ? "GitHub Dark" : "GitHub Light")
    }

    private static func load(_ url: URL) -> Self? {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let background = (json["background"] as? String).flatMap(NSColor.init(hex:)),
              let foreground = (json["foreground"] as? String).flatMap(NSColor.init(hex:))
        else { return nil }
        let entries = json["palette"] as? [String: String] ?? [:]
        let palette = (0..<16).map { entries[String($0)].flatMap(NSColor.init(hex:)) ?? foreground }
        return Self(name: url.deletingPathExtension().lastPathComponent,
                    background: background, foreground: foreground, palette: palette)
    }
}

/// The `theme` setting: unset, one theme, or a light/dark pair that follows the system appearance.
enum ThemeChoice: Equatable {
    case none
    case single(String)
    case pair(light: String, dark: String)

    init(_ value: String?) {
        let value = value?.trimmingCharacters(in: .whitespaces) ?? ""
        guard !value.isEmpty else { self = .none; return }
        var light: String?
        var dark: String?
        for part in value.split(separator: ",") {
            let pieces = part.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard pieces.count == 2 else { continue }
            if pieces[0] == "light" { light = pieces[1] }
            if pieces[0] == "dark" { dark = pieces[1] }
        }
        if let light, let dark {
            self = .pair(light: light, dark: dark)
        } else {
            self = .single(value)
        }
    }

    var value: SettingsValue {
        switch self {
        case .none: .null
        case .single(let name): .string(name)
        case .pair(let light, let dark): .string("light:\(light),dark:\(dark)")
        }
    }

    var names: [String] {
        switch self {
        case .none: []
        case .single(let name): [name]
        case .pair(let light, let dark): [light, dark]
        }
    }

    /// Whether the Themes page offers themes of this brightness. Light themes are hidden in
    /// Dark mode. Dark ones are hidden in Light mode only when the pair follows the system:
    /// a dark terminal on a light desktop is a common choice.
    func offers(dark: Bool, systemIsDark: Bool) -> Bool {
        if case .pair = self { return dark == systemIsDark }
        return dark || !systemIsDark
    }

    /// The theme in use now: the single one, or the pair's slot for the system appearance.
    @MainActor var current: ThemeFile? {
        switch self {
        case .none: nil
        case .single(let name): ThemeFile.named(name)
        case .pair(let light, let dark):
            ThemeFile.named(NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light)
        }
    }

    /// The choice after clicking `theme`: in a pair it replaces the slot of its brightness.
    func picking(_ theme: ThemeFile) -> Self {
        guard case .pair(let light, let dark) = self else { return .single(theme.name) }
        return theme.isDark ? .pair(light: light, dark: theme.name) : .pair(light: theme.name, dark: dark)
    }

    /// The choice after turning "Follow system appearance" on or off.
    @MainActor func following(_ follow: Bool) -> Self {
        switch (self, follow) {
        case (.pair(let light, let dark), false):
            let systemIsDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return .single(systemIsDark ? dark : light)
        case (.single(let name), true):
            guard let theme = ThemeFile.named(name) else { return self }
            let other = ThemeFile.counterpart(of: name, dark: !theme.isDark)
            return theme.isDark ? .pair(light: other, dark: name) : .pair(light: name, dark: other)
        case (.none, true):
            return .pair(light: "GitHub Light", dark: "GitHub Dark")
        default:
            return self
        }
    }
}
