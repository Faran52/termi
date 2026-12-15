import AppKit
import SwiftUI

// The pages of the Settings window, except Themes (ThemesPage.swift).

struct AppearancePage: View {
    let model: SettingsModel

    var body: some View {
        SettingsGroup("Window") {
            SliderRow(model: model, label: "Background opacity", key: "background-opacity",
                      range: 0.5...1, step: 0.05, default: 1) { String(format: "%.2f", $0) }
            ToggleRow(model: model, label: "Background blur", key: "background-blur", default: false)
            SliderRow(model: model, label: "Padding left and right", key: "window-padding-x",
                      range: 0...30, step: 1, default: 2) { "\(Int($0)) px" }
            SliderRow(model: model, label: "Padding top and bottom", key: "window-padding-y",
                      range: 0...30, step: 1, default: 2) { "\(Int($0)) px" }
        }
        SettingsGroup("Cursor") {
            ChoiceRow(model: model, label: "Cursor shape", key: "cursor-style", default: "block",
                      choices: [("block", "Block"), ("bar", "Bar"), ("underline", "Underline"),
                                ("block_hollow", "Hollow block")])
            ToggleRow(model: model, label: "Cursor blinks", key: "cursor-style-blink", default: true)
            ToggleRow(model: model, label: "Smooth movement", key: "cursor-smooth-movement", default: true)
            ToggleRow(model: model, label: "Smooth blinking", key: "cursor-smooth-blink", default: false)
        }
        SettingsGroup("Splits") {
            SliderRow(model: model, label: "Dim inactive panes", key: "unfocused-split-opacity",
                      range: 0.3...1, step: 0.05, default: 0.7) { String(format: "%.2f", $0) }
        }
    }
}

struct TextPage: View {
    let model: SettingsModel

    var body: some View {
        SettingsGroup("Font") {
            SettingRow("Font", key: "font-family") { FontPicker(model: model) }
            SliderRow(model: model, label: "Size", key: "font-size",
                      range: 9...24, step: 0.5, default: 13) { String(format: "%g pt", $0) }
            LineHeightRow(model: model)
        }
        VStack(alignment: .leading, spacing: 8) {
            SettingsHeading("Preview") { EmptyView() }
            TextPreview(model: model)
        }
    }
}

/// A few terminal lines in the chosen font, size and line height, in the current theme's colours.
private struct TextPreview: View {
    let model: SettingsModel

    var body: some View {
        let size = model.double("font-size", default: 13)
        let theme = ThemeChoice(model.string("theme")).current
        let palette = theme?.palette ?? []
        let colour = { (index: Int, fallback: Color) in
            palette.indices.contains(index) ? Color(nsColor: palette[index]) : fallback
        }
        let foreground = theme.map { Color(nsColor: $0.foreground) } ?? Color(white: 0.9)
        VStack(alignment: .leading, spacing: size * model.lineHeightPercent / 100 + size * 0.35) {
            HStack(spacing: size * 0.6) {
                Text(NSUserName()).foregroundStyle(colour(2, .green))
                Text("~/Projects/termi").foregroundStyle(colour(4, .blue))
                Text("main").foregroundStyle(colour(5, .purple))
            }
            Text("❯ git status")
            Text("On branch main, nothing to commit").foregroundStyle(colour(8, .gray))
        }
        .font(font(size: size))
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(theme.map { Color(nsColor: $0.background) } ?? Color(red: 0.05, green: 0.07, blue: 0.09),
                    in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
        .accessibilityLabel("Font preview")
    }

    /// The chosen family if it is installed, else the system monospaced font (JetBrains Mono,
    /// the default, is built into the engine rather than installed).
    private func font(size: Double) -> Font {
        if let family = model.string("font-family"),
           NSFontManager.shared.availableMembers(ofFontFamily: family) != nil {
            return .custom(family, size: size)
        }
        return .system(size: size, design: .monospaced)
    }
}

struct WindowPage: View {
    let model: SettingsModel

    var body: some View {
        SettingsGroup("Windows") {
            ChoiceRow(model: model, label: "Restore windows on relaunch", key: "window-save-state", default: "default",
                      choices: [("default", "System setting"), ("always", "Always"), ("never", "Never")])
            ToggleRow(model: model, label: "Ask before closing", key: "confirm-close-surface", default: true,
                      note: "Only when a command is still running")
        }
        SettingsGroup("Quitting") {
            ToggleRow(model: model, label: "Quit when the last window closes",
                      key: "quit-after-last-window-closed", default: true)
        }
    }
}

struct NotificationsPage: View {
    let model: SettingsModel

    var body: some View {
        SettingsGroup {
            ToggleRow(model: model, label: "System notifications", key: "desktop-notifications", default: true)
        }
        SettingsGroup("Long commands") {
            ChoiceRow(model: model, label: "Notify when a command finishes", key: "notify-on-command-finish",
                      default: "never",
                      choices: [("never", "Never"), ("unfocused", "In the background"), ("always", "Always")])
            ChoiceRow(model: model, label: "For commands longer than", key: "notify-on-command-finish-after",
                      default: "5s",
                      choices: [("5s", "5 seconds"), ("10s", "10 seconds"), ("30s", "30 seconds"),
                                ("1m", "1 minute"), ("5m", "5 minutes")])
                .disabled(model.raw("notify-on-command-finish") ?? "never" == "never")
        }
    }
}

struct InputPage: View {
    let model: SettingsModel

    var body: some View {
        SettingsGroup("Keyboard and mouse") {
            ToggleRow(model: model, label: "Option+click moves the cursor", key: "cursor-click-to-move", default: true)
            ChoiceRow(model: model, label: "Option key acts as Alt", key: "macos-option-as-alt", default: "false",
                      choices: [("false", "Off"), ("left", "Left Option"), ("right", "Right Option"),
                                ("true", "Both")])
        }
        SettingsGroup("Clipboard") {
            SettingRow("Copy on select", key: "copy-on-select") {
                // copy-on-select is none, primary or clipboard; macOS has no primary selection.
                Toggle("Copy on select", isOn: Binding(
                    get: { !["none", "false"].contains(model.raw("copy-on-select") ?? "none") },
                    set: { model.set("copy-on-select", .string($0 ? "clipboard" : "none")) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            ChoiceRow(model: model, label: "Programs may read the clipboard", key: "clipboard-read", default: "ask",
                      choices: [("ask", "Ask"), ("allow", "Allow"), ("deny", "Deny")],
                      note: "Requests from programs in the terminal (OSC 52)")
        }
        SettingsGroup("zsh",
                      footer: "Both come with Termi and apply to new shells. Each steps aside when your own " +
                          "zsh setup already loads it.") {
            ShellFeatureRow(model: model, label: "History suggestions", feature: "autosuggestions", default: true,
                            note: "A dimmed suggestion as you type; the right arrow accepts it")
            ShellFeatureRow(model: model, label: "fzf lists", feature: "fzf", default: true,
                            note: "Ctrl+R history, Ctrl+T files, Alt+C folders")
        }
    }
}

struct AdvancedPage: View {
    let model: SettingsModel
    let actions: SettingsActions

    var body: some View {
        let errors = actions.errorCount()
        let path = (model.fileURL.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        SettingsGroup("Settings file",
                      footer: "Every other option lives in settings.json. Changes made here are written " +
                          "there too, keeping your comments.") {
            SettingRow("settings.json", key: model.fileURL.path, note: path) {
                HStack(spacing: 8) {
                    Button("Open") { actions.openFile() }
                    Button("Reload") { actions.reload() }
                }
            }
            SettingRow("Errors", key: nil) {
                HStack(spacing: 8) {
                    Text(errors == 0 ? "None" : errors == 1 ? "1 error" : "\(errors) errors")
                        .foregroundStyle(errors == 0 ? .secondary : Color.red)
                    Button("Show") { actions.showErrors() }
                        .disabled(errors == 0)
                }
            }
        }
    }
}
