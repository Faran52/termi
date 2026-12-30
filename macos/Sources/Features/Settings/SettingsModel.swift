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

    @ObservationIgnored private let onPreviewTheme: @MainActor (String?) -> Void
    @ObservationIgnored private var previewTask: Task<Void, Never>?
    /// The theme under the pointer, and the one the terminals show instead of the saved one.
    @ObservationIgnored private var hoveredTheme: String?
    @ObservationIgnored private var previewedTheme: String?

    /// `onPreviewTheme` shows a theme without saving it; nil goes back to the saved one.
    init(
        fileURL: URL,
        onSave: @escaping @MainActor () -> Void,
        onPreviewTheme: @escaping @MainActor (String?) -> Void = { _ in }
    ) {
        self.fileURL = fileURL
        self.onSave = onSave
        self.onPreviewTheme = onPreviewTheme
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

    /// Whether settings.json gives the key a value. Without one, or with null, Termi's default applies.
    func isSet(_ key: String) -> Bool { values[key].map { !($0 is NSNull) } ?? false }

    // MARK: - Theme preview

    /// Shows the theme under the pointer in the open terminals after a short rest, so
    /// moving across the themes doesn't flash through each of them.
    func hoverTheme(_ name: String, inside: Bool) {
        if inside {
            hoveredTheme = name
        } else if hoveredTheme == name {
            // Entering the next theme can come before leaving this one.
            hoveredTheme = nil
        } else {
            return
        }
        previewTask?.cancel()
        previewTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, let self else { return }
            if let hoveredTheme {
                guard hoveredTheme != previewedTheme else { return }
                previewedTheme = hoveredTheme
                onPreviewTheme(hoveredTheme)
            } else {
                endThemePreview()
            }
        }
    }

    /// Back to the saved theme, if another one is being previewed.
    func endThemePreview() {
        previewTask?.cancel()
        previewTask = nil
        hoveredTheme = nil
        guard previewedTheme != nil else { return }
        previewedTheme = nil
        // A theme clicked a moment ago may not be in the file yet; saving also reloads.
        saveNow()
        onPreviewTheme(nil)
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

    /// adjust-cell-height as a percentage, 0 when unset or not a percentage.
    var lineHeightPercent: Double {
        let raw = string("adjust-cell-height") ?? ""
        return raw.hasSuffix("%") ? Double(raw.dropLast()) ?? 0 : 0
    }

    // MARK: - Fonts

    /// Installed fixed-pitch font families, plus the current one if it is not among them.
    func fontFamilies() -> [String] {
        let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
        var families = Set(names.compactMap { NSFont(name: $0, size: 12)?.familyName })
        if let current = string("font-family") { families.insert(current) }
        return families.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}

private extension NSNumber {
    var isBool: Bool { CFGetTypeID(self) == CFBooleanGetTypeID() }
}
