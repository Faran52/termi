import AppKit
import SwiftUI

/// The Themes page: a match-system-appearance switch, the bundled dark and light themes as
/// mini terminal previews (one row each until "Show all"), then your own themes and their folder.
struct ThemesPage: View {
    let model: SettingsModel
    /// A copy of `ThemeFile.all`, refreshed on appear so theme files added since show up.
    @State private var themes = ThemeFile.all
    @State private var systemIsDark = Self.readSystemIsDark()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let choice = ThemeChoice(model.string("theme"))
        let following = if case .pair = choice { true } else { false }
        let unknown = choice.names.filter { name in !themes.contains { $0.name == name } }
        let offered = themes.filter { choice.offers(dark: $0.isDark, systemIsDark: systemIsDark) }
        let custom = offered.filter(\.custom)
        let bundled = offered.filter { !$0.custom }
        let dark = bundled.filter(\.isDark)
        let light = bundled.filter { !$0.isDark }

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
        if !dark.isEmpty {
            ThemeSection(title: "Dark", themes: dark, choice: choice, model: model)
        }
        if !light.isEmpty {
            ThemeSection(title: "Light", themes: light, choice: choice, model: model)
        }
        if offered.count < themes.count {
            Text(systemIsDark ? "Light themes appear here when your Mac is in Light mode."
                : "Dark themes appear here when your Mac is in Dark mode.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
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
            systemIsDark = Self.readSystemIsDark()
        }
        .onChange(of: colorScheme) { systemIsDark = Self.readSystemIsDark() }
    }

    /// The Mac's own appearance. The app's can differ: `window-theme` may pin it to the terminal's.
    private static func readSystemIsDark() -> Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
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
