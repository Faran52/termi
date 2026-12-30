import SwiftUI

// The building blocks of a Settings page, in the macOS System Settings style: a semibold
// heading, a rounded group of rows, each row a label on the left and one control on the right.
// A row's settings.json key is its tooltip. A row whose key is set in settings.json gets a
// button that sets it to null, which puts Termi's default back.

extension EnvironmentValues {
    /// The model the rows on a page belong to, for their reset buttons.
    @Entry var settingsModel: SettingsModel?
    /// The sidebar's search text; rows that match it are highlighted.
    @Entry var settingsQuery = ""
}

/// A heading and a rounded group of rows with hairline dividers between them.
struct SettingsGroup<Content: View, Accessory: View>: View {
    let title: String?
    var footer: String?
    @ViewBuilder let accessory: () -> Accessory
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                SettingsHeading(title, accessory: accessory)
            }
            VStack(spacing: 0) {
                Group(subviews: content()) { rows in
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 {
                            Divider().padding(.leading, 14)
                        }
                        row
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 10))
            .background(.quinary.opacity(0.6), in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator.opacity(0.6), lineWidth: 0.5))
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension SettingsGroup where Accessory == EmptyView {
    init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, footer: footer, accessory: { EmptyView() }, content: content)
    }
}

/// A group heading, with an optional trailing accessory such as a "Show all" link.
struct SettingsHeading<Accessory: View>: View {
    let title: String
    @ViewBuilder let accessory: () -> Accessory

    init(_ title: String, @ViewBuilder accessory: @escaping () -> Accessory) {
        self.title = title
        self.accessory = accessory
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 12, weight: .semibold))
            Spacer()
            accessory().font(.system(size: 11))
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
    }
}

/// One row: the label (and an optional grey note under it) on the left, the control on the right.
struct SettingRow<Control: View>: View {
    let label: String
    let key: String?
    let note: String?
    /// False for a key that other rows share, where a reset would change those too.
    let resettable: Bool
    @ViewBuilder let control: () -> Control

    @Environment(\.settingsModel) private var model
    @Environment(\.settingsQuery) private var query

    init(
        _ label: String, key: String?, note: String? = nil, resettable: Bool = true,
        @ViewBuilder control: @escaping () -> Control
    ) {
        self.label = label
        self.key = key
        self.note = note
        self.resettable = resettable
        self.control = control
    }

    private var isMatch: Bool {
        SettingsSearch.matches(query, in: [label, key, note].compactMap(\.self))
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                if let note {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if resettable, let key, let model, model.isSet(key) {
                Button("Reset \(label)", systemImage: "arrow.uturn.backward") { model.set(key, .null) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                    .foregroundStyle(.tertiary)
                    .help("Back to the default")
            }
            control()
                .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 40)
        .background(isMatch ? Color.accentColor.opacity(0.14) : .clear)
        .contentShape(Rectangle())
        .help(key ?? "")
        .contextMenu {
            if let key {
                Button("Copy Setting Name") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(key, forType: .string)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Rounds a slider value to its step. Sliders get no `step:` because macOS then draws a
/// tick mark per step, which is a dense dotted line for fine steps like 0.5pt.
func snap(_ value: Double, to step: Double) -> Double {
    // The second rounding drops float noise (0.7000000000000001) before it reaches settings.json.
    ((value / step).rounded() * step * 1000).rounded() / 1000
}

struct ToggleRow: View {
    let model: SettingsModel
    let label: String
    let key: String
    let `default`: Bool
    var note: String?

    var body: some View {
        SettingRow(label, key: key, note: note) {
            Toggle(label, isOn: Binding(
                get: { model.bool(key, default: `default`) },
                set: { model.set(key, .bool($0)) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }
    }
}

struct ChoiceRow: View {
    let model: SettingsModel
    let label: String
    let key: String
    let `default`: String
    let choices: [(value: String, title: String)]
    var note: String?

    var body: some View {
        let current = model.raw(key) ?? `default`
        SettingRow(label, key: key, note: note) {
            Picker(label, selection: Binding(
                get: { current },
                // An empty choice stands for the default: no setting.
                set: { model.set(key, $0.isEmpty ? .null : Self.value($0)) }
            )) {
                ForEach(choices, id: \.value) { Text($0.title).tag($0.value) }
                // A value set by hand that the list doesn't offer.
                if !choices.contains(where: { $0.value == current }) {
                    Text(current).tag(current)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .buttonStyle(.borderless)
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

/// A slider and its value, which never wraps ("14.5 pt").
struct SettingSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Slider(value: $value, in: range) { Text(label) }
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 150)
            Text(text)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 52, alignment: .trailing)
        }
    }
}

struct SliderRow: View {
    let model: SettingsModel
    let label: String
    let key: String
    let range: ClosedRange<Double>
    let step: Double
    let `default`: Double
    let note: String?
    let format: (Double) -> String

    init(model: SettingsModel, label: String, key: String, range: ClosedRange<Double>, step: Double,
         default value: Double, note: String? = nil, format: @escaping (Double) -> String) {
        self.note = note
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
        SettingRow(label, key: key, note: note) {
            SettingSlider(label: label,
                          value: Binding(get: { value }, set: { model.set(key, .number(snap($0, to: step))) }),
                          range: range, text: format(value))
        }
    }
}

/// adjust-cell-height as a percentage; 0% removes the adjustment.
struct LineHeightRow: View {
    let model: SettingsModel

    var body: some View {
        let raw = model.string("adjust-cell-height") ?? ""
        let percent = model.lineHeightPercent
        SettingRow("Line height", key: "adjust-cell-height") {
            SettingSlider(label: "Line height", value: Binding(
                get: { percent },
                set: {
                    let snapped = snap($0, to: 5)
                    model.set("adjust-cell-height", snapped == 0 ? .null : .string("\(Int(snapped))%"))
                }
            ), range: -10...40, text: raw.isEmpty || raw.hasSuffix("%") ? "\(Int(percent))%" : raw)
        }
    }
}

struct FontPicker: View {
    let model: SettingsModel
    @State private var families: [String] = []

    var body: some View {
        let current = model.string("font-family") ?? ""
        Picker("Font", selection: Binding(get: { current }, set: { setFamily($0) })) {
            Text("Default (JetBrains Mono)").tag("")
            ForEach(families, id: \.self) { Text($0).font(.custom($0, size: 13)).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .buttonStyle(.borderless)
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
