import SwiftUI

/// Reads and edits `shell-integration-features` one feature at a time. The value is a
/// comma-separated list such as "no-cursor,sudo", where a missing feature keeps its
/// default, or "true" / "false" alone for every feature.
enum ShellFeatures {
    /// Every feature, so "true" or "false" can be spelled out when one of them changes.
    static let all = ["cursor", "sudo", "title", "ssh-env", "ssh-terminfo", "path", "autosuggestions", "fzf"]

    /// Whether `feature` is on in `raw` (nil when the key is unset).
    static func isOn(_ feature: String, in raw: String?, default value: Bool) -> Bool {
        let parts = tokens(raw)
        if parts == ["true"] { return true }
        if parts == ["false"] { return false }
        var on = value
        for part in parts {
            if part == feature { on = true }
            if part == "no-" + feature { on = false }
        }
        return on
    }

    /// `raw` with `feature` switched on or off; the other entries are kept. Empty when
    /// every feature is back at its default.
    static func setting(_ feature: String, on: Bool, in raw: String?, default value: Bool) -> String {
        var parts = tokens(raw)
        if parts == ["true"] || parts == ["false"] {
            let allOn = parts == ["true"]
            parts = all.map { allOn ? $0 : "no-" + $0 }
        }
        parts.removeAll { $0 == feature || $0 == "no-" + feature }
        if on != value { parts.append(on ? feature : "no-" + feature) }
        return parts.joined(separator: ",")
    }

    private static func tokens(_ raw: String?) -> [String] {
        (raw ?? "").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

/// A switch for one entry of `shell-integration-features`.
struct ShellFeatureRow: View {
    let model: SettingsModel
    let label: String
    let feature: String
    let `default`: Bool
    var note: String?

    private static let key = "shell-integration-features"

    var body: some View {
        SettingRow(label, key: Self.key, note: note, resettable: false) {
            Toggle(label, isOn: Binding(
                get: { ShellFeatures.isOn(feature, in: model.raw(Self.key), default: `default`) },
                set: {
                    let value = ShellFeatures.setting(feature, on: $0, in: model.raw(Self.key), default: `default`)
                    // An empty list would be an error; null puts every feature back to its default.
                    model.set(Self.key, value.isEmpty ? .null : .string(value))
                }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }
    }
}
