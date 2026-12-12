import SwiftUI

/// The Settings window: a curated set of options on six pages. Everything
/// else stays in settings.json (Advanced opens it).
struct SettingsView: View {
    enum Page: String, CaseIterable, Identifiable {
        case appearance = "Appearance"
        case text = "Text"
        case window = "Window"
        case notifications = "Notifications"
        case input = "Input & clipboard"
        case advanced = "Advanced"

        var id: Self { self }

        var symbol: String {
            switch self {
            case .appearance: "paintbrush"
            case .text: "textformat"
            case .window: "macwindow"
            case .notifications: "bell.badge"
            case .input: "keyboard"
            case .advanced: "gearshape.2"
            }
        }
    }

    let model: SettingsModel
    let actions: SettingsActions
    @State private var page: Page = .appearance

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { page in
                Label(page.rawValue, systemImage: page.symbol).tag(page)
            }
            .navigationSplitViewColumnWidth(200)
        } detail: {
            Form {
                if let problem = model.problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .symbolRenderingMode(.multicolor)
                    }
                }
                switch page {
                case .appearance: AppearancePage(model: model)
                case .text: TextPage(model: model)
                case .window: WindowPage(model: model)
                case .notifications: NotificationsPage(model: model)
                case .input: InputPage(model: model)
                case .advanced: AdvancedPage(model: model, actions: actions)
                }
            }
            .formStyle(.grouped)
            .navigationTitle(page.rawValue)
        }
        .frame(minWidth: 760, minHeight: 520)
    }
}

/// What the Advanced page's buttons do; the controller fills these in.
struct SettingsActions {
    var openFile: @MainActor () -> Void
    var reload: @MainActor () -> Void
    var showErrors: @MainActor () -> Void
    var errorCount: @MainActor () -> Int
}

// MARK: - Pages

private struct AppearancePage: View {
    let model: SettingsModel

    var body: some View {
        Section {
            SettingRow("Theme", key: "theme") { ThemePicker(model: model) }
            SliderRow(model: model, label: "Background opacity", key: "background-opacity",
                      range: 0.5...1, step: 0.05, default: 1) { String(format: "%.2f", $0) }
            ToggleRow(model: model, label: "Background blur", key: "background-blur", default: false)
            SettingRow("Window padding", key: "window-padding-x / window-padding-y") {
                VStack(alignment: .trailing) {
                    PaddingSlider(model: model, axis: "Horizontal", key: "window-padding-x")
                    PaddingSlider(model: model, axis: "Vertical", key: "window-padding-y")
                }
            }
            ChoiceRow(model: model, label: "Cursor shape", key: "cursor-style", default: "block",
                      choices: [("block", "Block"), ("bar", "Bar"), ("underline", "Underline"),
                                ("block_hollow", "Hollow block")])
            ToggleRow(model: model, label: "Cursor blinks", key: "cursor-style-blink", default: true)
            SliderRow(model: model, label: "Dim inactive panes", key: "unfocused-split-opacity",
                      range: 0.3...1, step: 0.05, default: 0.7) { String(format: "%.2f", $0) }
        }
    }
}

private struct TextPage: View {
    let model: SettingsModel

    var body: some View {
        Section {
            SettingRow("Font", key: "font-family") { FontPicker(model: model) }
            SliderRow(model: model, label: "Font size", key: "font-size",
                      range: 9...24, step: 0.5, default: 13) { String(format: "%gpt", $0) }
            SettingRow("Line height", key: "adjust-cell-height") { LineHeightSlider(model: model) }
        }
    }
}

private struct WindowPage: View {
    let model: SettingsModel

    var body: some View {
        Section {
            ChoiceRow(model: model, label: "Restore windows on relaunch", key: "window-save-state", default: "default",
                      choices: [("default", "System setting"), ("always", "Always"), ("never", "Never")])
            ToggleRow(model: model, label: "Ask before closing", key: "confirm-close-surface", default: true)
            ToggleRow(model: model, label: "Quit when the last window closes",
                      key: "quit-after-last-window-closed", default: false)
        }
    }
}

private struct NotificationsPage: View {
    let model: SettingsModel

    var body: some View {
        Section {
            ToggleRow(model: model, label: "System notifications", key: "desktop-notifications", default: true)
            ChoiceRow(model: model, label: "Notify when a long command finishes", key: "notify-on-command-finish",
                      default: "never",
                      choices: [("never", "Never"), ("unfocused", "When Termi is in the background"),
                                ("always", "Always")])
            ChoiceRow(model: model, label: "After how long", key: "notify-on-command-finish-after", default: "5s",
                      choices: [("5s", "5 seconds"), ("10s", "10 seconds"), ("30s", "30 seconds"),
                                ("1m", "1 minute"), ("5m", "5 minutes")])
                .disabled(model.raw("notify-on-command-finish") ?? "never" == "never")
        }
    }
}

private struct InputPage: View {
    let model: SettingsModel

    var body: some View {
        Section {
            ToggleRow(model: model, label: "Option+click moves the cursor", key: "cursor-click-to-move", default: true)
            ChoiceRow(model: model, label: "Option key acts as Alt", key: "macos-option-as-alt", default: "false",
                      choices: [("false", "Off"), ("left", "Left Option"), ("right", "Right Option"),
                                ("true", "Both")])
            ChoiceRow(model: model, label: "Copy on select", key: "copy-on-select", default: "none",
                      choices: [("none", "Off"), ("clipboard", "Copy to the clipboard")])
            ChoiceRow(model: model, label: "Programs may read the clipboard", key: "clipboard-read", default: "ask",
                      choices: [("ask", "Ask"), ("allow", "Allow"), ("deny", "Deny")])
        }
    }
}

private struct AdvancedPage: View {
    let model: SettingsModel
    let actions: SettingsActions

    var body: some View {
        Section {
            LabeledContent {
                HStack {
                    Button("Open Settings File") { actions.openFile() }
                    Button("Reload") { actions.reload() }
                    Button("Show Errors") { actions.showErrors() }
                        .disabled(actions.errorCount() == 0)
                }
            } label: {
                RowLabel(label: "Settings file", key: model.fileURL.path(percentEncoded: false)
                    .replacingOccurrences(of: NSHomeDirectory(), with: "~"))
            }
        } footer: {
            Text("Every other option lives in settings.json. Changes made here are written there too, " +
                 "keeping your comments.")
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Rows

private struct RowLabel: View {
    let label: String
    let key: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
            Text(key)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
    }
}

private struct SettingRow<Control: View>: View {
    let label: String
    let key: String
    @ViewBuilder let control: () -> Control

    init(_ label: String, key: String, @ViewBuilder control: @escaping () -> Control) {
        self.label = label
        self.key = key
        self.control = control
    }

    var body: some View {
        LabeledContent {
            control()
        } label: {
            RowLabel(label: label, key: key)
        }
    }
}

private struct ToggleRow: View {
    let model: SettingsModel
    let label: String
    let key: String
    let `default`: Bool

    var body: some View {
        Toggle(isOn: Binding(
            get: { model.bool(key, default: `default`) },
            set: { model.set(key, .bool($0)) }
        )) {
            RowLabel(label: label, key: key)
        }
        .toggleStyle(.switch)
    }
}

private struct ChoiceRow: View {
    let model: SettingsModel
    let label: String
    let key: String
    let `default`: String
    let choices: [(value: String, title: String)]

    var body: some View {
        let current = model.raw(key) ?? `default`
        Picker(selection: Binding(
            get: { current },
            set: { model.set(key, Self.value($0)) }
        )) {
            ForEach(choices, id: \.value) { Text($0.title).tag($0.value) }
            // A value set by hand that the list doesn't offer.
            if !choices.contains(where: { $0.value == current }) {
                Text(current).tag(current)
            }
        } label: {
            RowLabel(label: label, key: key)
        }
    }

    /// Booleans are written as JSON booleans, everything else as strings.
    private static func value(_ s: String) -> SettingsValue {
        switch s {
        case "true": .bool(true)
        case "false": .bool(false)
        default: .string(s)
        }
    }
}

private struct SliderRow: View {
    let model: SettingsModel
    let label: String
    let key: String
    let range: ClosedRange<Double>
    let step: Double
    let `default`: Double
    let format: (Double) -> String

    init(model: SettingsModel, label: String, key: String, range: ClosedRange<Double>, step: Double,
         default value: Double, format: @escaping (Double) -> String) {
        self.model = model
        self.label = label
        self.key = key
        self.range = range
        self.step = step
        self.default = value
        self.format = format
    }

    var body: some View {
        let value = model.double(key, default: `default`)
        SettingRow(label, key: key) {
            HStack {
                Slider(value: Binding(get: { value }, set: { model.set(key, .number($0)) }),
                       in: range, step: step)
                    .frame(width: 180)
                Text(format(value))
                    .monospacedDigit()
                    .frame(width: 48, alignment: .trailing)
            }
        }
    }
}

private struct PaddingSlider: View {
    let model: SettingsModel
    let axis: String
    let key: String

    var body: some View {
        let value = model.double(key, default: 2)
        HStack {
            Text(axis).foregroundStyle(.secondary)
            Slider(value: Binding(get: { value }, set: { model.set(key, .number($0)) }), in: 0...30, step: 1)
                .frame(width: 140)
            Text("\(Int(value))px")
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
    }
}

/// adjust-cell-height as a percentage; 0% removes the adjustment.
private struct LineHeightSlider: View {
    let model: SettingsModel

    var body: some View {
        let raw = model.string("adjust-cell-height") ?? ""
        let percent = raw.hasSuffix("%") ? Double(raw.dropLast()) ?? 0 : 0
        HStack {
            Slider(value: Binding(
                get: { percent },
                set: { model.set("adjust-cell-height", $0 == 0 ? .null : .string("\(Int($0))%")) }
            ), in: -10...40, step: 5)
                .frame(width: 180)
            Text(raw.isEmpty || raw.hasSuffix("%") ? "\(Int(percent))%" : raw)
                .monospacedDigit()
                .frame(width: 48, alignment: .trailing)
        }
    }
}

private struct FontPicker: View {
    let model: SettingsModel
    @State private var families: [String] = []

    var body: some View {
        let current = model.string("font-family") ?? ""
        Picker("", selection: Binding(get: { current }, set: { setFamily($0) })) {
            Text("Default (JetBrains Mono)").tag("")
            ForEach(families, id: \.self) { Text($0).font(.custom($0, size: 13)).tag($0) }
        }
        .labelsHidden()
        .frame(width: 240)
        .onAppear { families = model.fontFamilies() }
    }

    /// Replaces the first family and keeps any fallbacks listed after it.
    private func setFamily(_ family: String) {
        if family.isEmpty { return model.set("font-family", .null) }
        if let list = model.values["font-family"] as? [String], list.count > 1 {
            model.set("font-family", .strings([family] + list.dropFirst()))
        } else {
            model.set("font-family", .string(family))
        }
    }
}

private struct ThemePicker: View {
    let model: SettingsModel

    var body: some View {
        let current = model.string("theme") ?? ""
        HStack(spacing: 6) {
            ForEach(SettingsModel.featuredThemes, id: \.self) { name in
                Button { model.set("theme", .string(name)) } label: {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color(nsColor: SettingsModel.background(ofTheme: name) ?? .black))
                        .frame(width: 36, height: 22)
                        .overlay {
                            RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(current == name ? Color.accentColor : Color.secondary.opacity(0.4),
                                              lineWidth: current == name ? 2 : 1)
                        }
                }
                .buttonStyle(.plain)
                .help(name)
            }
            Picker("", selection: Binding(
                get: { current },
                set: { model.set("theme", $0.isEmpty ? .null : .string($0)) }
            )) {
                Text("Default").tag("")
                if !current.isEmpty, !SettingsModel.themeNames.contains(current) {
                    Text(current).tag(current)
                }
                Divider()
                ForEach(SettingsModel.themeNames, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .frame(width: 180)
        }
    }
}
