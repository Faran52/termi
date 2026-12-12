import AppKit
import Foundation

/// The values shown on the Settings page, read from and written to settings.json.
///
/// Keys missing from the file show Termi's default. Each change is written
/// into the file (comments and layout kept) and the configuration is reloaded
/// shortly after the last change, so dragging a slider writes once.
@MainActor
@Observable
final class SettingsModel {
    let fileURL: URL

    /// The parsed top-level values of settings.json.
    private(set) var values: [String: Any] = [:]

    /// Why the file could not be read or written, if it could not.
    private(set) var problem: String?

    @ObservationIgnored private var document = SettingsDocument(text: "{}")
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private let onSave: @MainActor () -> Void

    init(fileURL: URL, onSave: @escaping @MainActor () -> Void) {
        self.fileURL = fileURL
        self.onSave = onSave
        load()
    }

    /// Reads settings.json again (it may have been edited by hand).
    func load() {
        saveNow()
        do {
            let text = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
            document = SettingsDocument(text: text)
            values = try document.values()
            problem = nil
        } catch {
            values = [:]
            problem = "settings.json could not be read, so changes here are not saved. " +
                "Fix the file or check the errors. (\(error.localizedDescription))"
        }
    }

    /// Sets a key in settings.json and schedules the write and reload.
    func set(_ key: String, _ value: SettingsValue) {
        guard problem == nil else { return }
        do {
            try document.set(key, to: value)
            values = try document.values()
        } catch {
            problem = "Could not update \(key) in settings.json: \(error.localizedDescription)"
            return
        }

        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes pending changes now, if any.
    func saveNow() {
        guard let task = saveTask else { return }
        task.cancel()
        saveTask = nil
        do {
            try document.text.write(to: fileURL, atomically: true, encoding: .utf8)
            onSave()
        } catch {
            problem = "Could not write settings.json: \(error.localizedDescription)"
        }
    }

    // MARK: - Typed reads

    func string(_ key: String) -> String? {
        switch values[key] {
        case let s as String: return s
        case let list as [Any]: return list.first as? String
        case let n as NSNumber where !n.isBool: return n.stringValue
        default: return nil
        }
    }

    func double(_ key: String, default value: Double) -> Double {
        switch values[key] {
        case let n as NSNumber where !n.isBool: return n.doubleValue
        case let s as String: return Double(s.split(separator: ",").first.map(String.init) ?? s) ?? value
        default: return value
        }
    }

    func bool(_ key: String, default value: Bool) -> Bool {
        switch values[key] {
        case let n as NSNumber where n.isBool: return n.boolValue
        case let s as String: return s == "true" ? true : s == "false" ? false : value
        default: return value
        }
    }

    /// The raw value as config text ("true", "left", "30s"), or nil when unset.
    func raw(_ key: String) -> String? {
        switch values[key] {
        case let n as NSNumber where n.isBool: return n.boolValue ? "true" : "false"
        default: return string(key)
        }
    }

    // MARK: - Fonts and themes

    /// Installed fixed-pitch font families, plus the current one if it is not among them.
    func fontFamilies() -> [String] {
        let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
        var families = Set(names.compactMap { NSFont(name: $0, size: 12)?.familyName })
        if let current = string("font-family") { families.insert(current) }
        return families.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// The theme files bundled with Termi.
    static let themeNames: [String] = {
        guard let dir = themesDirectory,
              let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        return files.filter { !$0.hasPrefix(".") }.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }()

    /// The themes shown as swatches.
    static let featuredThemes = [
        "Catppuccin Mocha", "Dracula", "iTerm2 Solarized Dark", "iTerm2 Solarized Light", "Nord",
    ].filter { themeNames.contains($0) }

    /// A theme's background colour, read from its file.
    static func background(ofTheme name: String) -> NSColor? {
        guard let url = themesDirectory?.appendingPathComponent(name),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, parts[0] == "background" else { continue }
            return NSColor(hex: parts[1])
        }
        return nil
    }

    private static var themesDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("termi/themes")
    }
}

private extension NSNumber {
    var isBool: Bool { CFGetTypeID(self) == CFBooleanGetTypeID() }
}
