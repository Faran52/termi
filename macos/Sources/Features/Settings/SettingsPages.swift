import AppKit
import SwiftUI

// The pages of the Settings window, except Themes (ThemesPage.swift).

struct AppearancePage: View {
    let model: SettingsModel

    var body: some View {
        TerminalPreview(model: model, showsWindow: true)
        SettingsGroup("Window") {
            SliderRow(model: model, label: "Background opacity", key: "background-opacity",
                      range: 0.5...1, step: 0.05, default: 1) { String(format: "%.2f", $0) }
            ToggleRow(model: model, label: "Background blur", key: "background-blur", default: false)
            SliderRow(model: model, label: "Padding left and right", key: "window-padding-x",
                      range: 0...30, step: 1, default: 2) { "\(Int($0)) px" }
            SliderRow(model: model, label: "Padding top and bottom", key: "window-padding-y",
                      range: 0...30, step: 1, default: 2) { "\(Int($0)) px" }
            SliderRow(model: model, label: "Minimum contrast", key: "minimum-contrast",
                      range: 1...7, step: 0.5, default: 1,
                      note: "Raise it when a program's text is hard to read") { String(format: "%g", $0) }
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
        SettingsGroup("Languages") {
            ToggleRow(model: model, label: "Right-to-left text", key: "right-to-left-text", default: true,
                      note: "Draws Arabic, Urdu, Persian and Hebrew from right to left, with joined letters")
        }
        VStack(alignment: .leading, spacing: 8) {
            SettingsHeading("Preview") { EmptyView() }
            TerminalPreview(model: model)
        }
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
        SettingsGroup("Tabs") {
            ChoiceRow(model: model, label: "Tab colours by project", key: "macos-tab-color-by-project",
                      default: "remember",
                      choices: [("remember", "Remember mine"), ("automatic", "Automatic"), ("off", "Off")],
                      note: "New tabs in a project get the colour you picked there. Automatic colours the rest too.")
            ChoiceRow(model: model, label: "New tabs open", key: "window-new-tab-position", default: "current",
                      choices: [("current", "After the current tab"), ("end", "At the end")])
            ToggleRow(model: model, label: "New tabs start in the same folder",
                      key: "tab-inherit-working-directory", default: true)
        }
        SettingsGroup("Bars") {
            ChoiceRow(model: model, label: "Title bar", key: "macos-titlebar-style", default: "transparent",
                      choices: [("transparent", "Terminal colour"), ("native", "Standard"),
                                ("tabs", "Tabs in the title bar"), ("hidden", "Hidden")],
                      note: "Applies to new windows")
            ToggleRow(model: model, label: "Bottom bar", key: "macos-attach-bar", default: true,
                      note: "Attach button, git branch and the last command")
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
        SettingsGroup("Claude Code") {
            ToggleRow(model: model, label: "Notify when it finishes", key: "notify-on-agent-finish", default: true,
                      note: "When its tab or window isn't visible. The tab also gets a green dot.")
                .disabled(!model.bool("desktop-notifications", default: true))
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
        SettingsGroup("Pointer and passwords") {
            ToggleRow(model: model, label: "Keep the command in view", key: "sticky-command-header", default: true,
                      note: "While you scroll through its output. Click it to go to the command.")
            ToggleRow(model: model, label: "Hide the pointer while typing", key: "mouse-hide-while-typing",
                      default: false)
            ToggleRow(model: model, label: "Focus the pane under the pointer", key: "focus-follows-mouse",
                      default: false)
            ToggleRow(model: model, label: "Secure input at password prompts", key: "macos-auto-secure-input",
                      default: true, note: "Other apps can't read the keyboard while you type a password")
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
        SettingsGroup("Updates") {
            ChoiceRow(model: model, label: "New versions", key: "auto-update", default: "",
                      choices: [("", "As first chosen"), ("off", "Don't check"), ("check", "Tell me"),
                                ("download", "Download and tell me")])
        }
    }
}
