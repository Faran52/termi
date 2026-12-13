import AppKit
import SwiftUI

/// A theme bundled with Termi, read from its JSON file in the app's resources.
struct BundledTheme: Identifiable, Equatable {
    let name: String
    let background: NSColor
    let foreground: NSColor
    /// The 16 ANSI colours; missing entries fall back to the foreground.
    let palette: [NSColor]

    var id: String { name }

    /// Dark when the background's luminance is below the midpoint.
    var isDark: Bool {
        guard let rgb = background.usingColorSpace(.sRGB) else { return true }
        let luminance = 0.2126 * rgb.redComponent + 0.7152 * rgb.greenComponent + 0.0722 * rgb.blueComponent
        return luminance < 0.5
    }

    /// Every bundled theme, sorted by name.
    static let all: [Self] = {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("termi/themes"),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else { return [] }
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap(load)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }()

    static func named(_ name: String) -> Self? {
        all.first { $0.name == name }
    }

    /// The theme of the other brightness that best matches `name` (most words in common,
    /// ignoring "Dark" and "Light"), else the GitHub pair.
    static func counterpart(of name: String, dark: Bool) -> String {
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

    /// The choice after clicking `theme`: in a pair it replaces the slot of its brightness.
    func picking(_ theme: BundledTheme) -> Self {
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
            guard let theme = BundledTheme.named(name) else { return self }
            let other = BundledTheme.counterpart(of: name, dark: !theme.isDark)
            return theme.isDark ? .pair(light: other, dark: name) : .pair(light: name, dark: other)
        case (.none, true):
            return .pair(light: "GitHub Light", dark: "GitHub Dark")
        default:
            return self
        }
    }
}

/// The Themes page: a follow-system switch and a preview card per bundled theme, dark and light apart.
struct ThemesPage: View {
    let model: SettingsModel

    var body: some View {
        let choice = ThemeChoice(model.string("theme"))
        let following = if case .pair = choice { true } else { false }
        let unknown = choice.names.filter { BundledTheme.named($0) == nil }

        Section {
            Toggle(isOn: Binding(
                get: { following },
                set: { model.set("theme", choice.following($0).value) }
            )) {
                RowLabel(label: "Follow system appearance", key: "theme = light:…,dark:…")
            }
            .toggleStyle(.switch)
            if !unknown.isEmpty {
                Label("settings.json names \(unknown.joined(separator: " and ")), which Termi doesn't bundle.",
                      systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            }
            if choice != .none {
                Button("Use built-in colours (no theme)") { model.set("theme", .null) }
            }
        } footer: {
            if following {
                Text("Pick one dark and one light theme; Termi switches with macOS.")
            }
        }

        ThemeSection(title: following ? "Dark (used in Dark Mode)" : "Dark", dark: true, choice: choice, model: model)
        ThemeSection(title: following ? "Light (used in Light Mode)" : "Light", dark: false, choice: choice,
                     model: model)
    }
}

private struct ThemeSection: View {
    let title: String
    let dark: Bool
    let choice: ThemeChoice
    let model: SettingsModel

    var body: some View {
        Section(title) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 10)], spacing: 10) {
                ForEach(BundledTheme.all.filter { $0.isDark == dark }) { theme in
                    ThemeCard(theme: theme, selected: choice.names.contains(theme.name)) {
                        model.set("theme", choice.picking(theme).value)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct ThemeCard: View {
    let theme: BundledTheme
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(preview)
                    .font(.system(size: 10, design: .monospaced))
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color(nsColor: theme.background))
                swatches(theme.palette[0..<8], height: 8)
                swatches(theme.palette[8..<16], height: 6)
                HStack {
                    Text(theme.name).font(.caption).lineLimit(1)
                    Spacer(minLength: 4)
                    if selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(.quaternary.opacity(0.5))
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.3),
                                  lineWidth: selected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(theme.name)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func swatches(_ colors: ArraySlice<NSColor>, height: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                Color(nsColor: color)
            }
        }
        .frame(height: height)
    }

    /// A short prompt, `ls` and some coloured words in the theme's colours.
    private var preview: AttributedString {
        let segments: [(String, Int?)] = [
            ("➜", 2), (" ", nil), ("~/termi", 6), (" ", nil), ("git:(", 4), ("main", 1), (")", 4), ("\n", nil),
            ("src", 4), ("  ", nil), ("build.zig", 2), ("  ", nil), ("macos", 5), ("\n", nil),
            ("error:", 1), (" ", nil), ("warn", 3), (" ", nil), ("# note", 8),
        ]
        var text = AttributedString()
        for (string, index) in segments {
            var part = AttributedString(string)
            part.foregroundColor = Color(nsColor: index.map { theme.palette[$0] } ?? theme.foreground)
            text += part
        }
        return text
    }
}
