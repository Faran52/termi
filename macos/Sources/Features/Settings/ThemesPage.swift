import AppKit
import SwiftUI

/// The Themes page: a match-system-appearance switch, the bundled dark and light themes as
/// mini terminal previews (one row each until "Show all"), then your own themes and their folder.
struct ThemesPage: View {
    let model: SettingsModel
    /// A copy of `ThemeFile.all`, refreshed on appear so theme files added since show up.
    @State private var themes = ThemeFile.all

    var body: some View {
        let choice = ThemeChoice(model.string("theme"))
        let following = if case .pair = choice { true } else { false }
        let unknown = choice.names.filter { name in !themes.contains { $0.name == name } }
        let custom = themes.filter(\.custom)
        let bundled = themes.filter { !$0.custom }

        SettingsGroup {
            SettingRow("Match system appearance", key: "theme = light:…,dark:…",
                       note: "A light theme in Light mode, a dark one in Dark mode") {
                Toggle("Match system appearance", isOn: Binding(
                    get: { following },
                    set: { model.set("theme", choice.following($0).value) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
        }
        if !unknown.isEmpty {
            Label("settings.json names \(unknown.joined(separator: " and ")), which isn't in any themes folder.",
                  systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        ThemeSection(title: "Dark", themes: bundled.filter(\.isDark), choice: choice, model: model)
        ThemeSection(title: "Light", themes: bundled.filter { !$0.isDark }, choice: choice, model: model)
        if !custom.isEmpty {
            ThemeSection(title: "Your themes", themes: custom, choice: choice, model: model)
        }
        VStack(alignment: .leading, spacing: 8) {
            SettingsGroup(custom.isEmpty ? "Your themes" : nil) {
                SettingRow("Themes folder", key: Self.folderLabel, note: "Theme files you add there appear here") {
                    Button("Open") { openUserFolder() }
                }
            }
            if choice != .none {
                Button("Use built-in colours instead") { model.set("theme", .null) }
                    .buttonStyle(.link)
                    .font(.caption)
                    .padding(.horizontal, 4)
                    .help("Removes the theme setting")
            }
        }
        .onAppear {
            ThemeFile.reload()
            themes = ThemeFile.all
        }
    }

    /// The user folder with the home directory shown as `~`.
    private static var folderLabel: String {
        (ThemeFile.userFolder.path as NSString).abbreviatingWithTildeInPath
    }

    /// Creates the user themes folder if needed and shows it in Finder.
    private func openUserFolder() {
        let folder = ThemeFile.userFolder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }
}
