import AppKit
import SwiftUI

/// A SwiftUI view displaying a color palette for tab color selection.
/// Used as a custom view inside an NSMenuItem in the tab context menu.
struct TabColorMenuView: View {
    @State private var currentSelection: TerminalTabColor
    let onSelect: (TerminalTabColor) -> Void
    let onPickCustom: () -> Void

    init(
        selectedColor: TerminalTabColor,
        onSelect: @escaping (TerminalTabColor) -> Void,
        onPickCustom: @escaping () -> Void
    ) {
        self._currentSelection = State(initialValue: selectedColor)
        self.onSelect = onSelect
        self.onPickCustom = onPickCustom
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Tab Color")
                .padding(.bottom, 2)

            ForEach(Self.paletteRows(selected: currentSelection), id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(row, id: \.self) { swatch in
                        TabColorSwatch(
                            swatch: swatch,
                            isSelected: swatch == .color(currentSelection)
                        ) {
                            switch swatch {
                            case .color(let color) where !color.isCustom:
                                currentSelection = color
                                onSelect(color)
                            default:
                                onPickCustom()
                            }
                        }
                    }
                }
                // The swatch circles are inset 2pt in their frames; line their edge up with the text.
                .padding(.leading, -TabColorSwatch.circleInset)
            }
        }
        .padding(.leading, Self.leadingPadding)
        .padding(.trailing, 12)
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    /// The palette in rows of `rowLength`: the presets, then the custom swatch, which
    /// shows the tab's custom colour when it has one (else a colour wheel).
    static func paletteRows(selected: TerminalTabColor) -> [[PaletteSwatch]] {
        let custom: PaletteSwatch = selected.isCustom ? .color(selected) : .customWheel
        let swatches = paletteOrder.map(PaletteSwatch.color) + [custom]
        return stride(from: 0, to: swatches.count, by: rowLength).map {
            Array(swatches[$0..<min($0 + rowLength, swatches.count)])
        }
    }

    static let rowLength = 6

    /// Presets in hue order, as shown (`TerminalTabColor.presets` is their stored order).
    static let paletteOrder: [TerminalTabColor] = [
        .none, .blue, .purple, .pink, .red, .orange,
        .yellow, .green, .teal, .brown, .graphite,
    ]

    /// Where the menu's item titles start, measured in the tab context menu on macOS 27
    /// (the menu shows no item icons there, so the text is not pushed past an icon gutter).
    static let leadingPadding: CGFloat = 16
}

/// A swatch in the palette: a colour, or the colour wheel that picks a custom colour.
enum PaletteSwatch: Hashable {
    case color(TerminalTabColor)
    case customWheel
}

/// A single color swatch button in the tab color palette.
private struct TabColorSwatch: View {
    static let circleInset: CGFloat = 2

    let swatch: PaletteSwatch
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                switch swatch {
                case .color(.none):
                    Image(systemName: isSelected ? "circle.slash" : "circle")
                        .foregroundStyle(.secondary)
                case .customWheel:
                    Circle()
                        .fill(AngularGradient(
                            colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                            center: .center
                        ))
                        .frame(width: 20 - 2 * Self.circleInset, height: 20 - 2 * Self.circleInset)
                case .color(let color):
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle.fill")
                        .foregroundStyle(Color(nsColor: color.displayColor ?? .clear))
                }
            }
            .font(.system(size: 16))
            .frame(width: 20, height: 20)
        }
        .buttonStyle(.plain)
        .help(helpText)
    }

    private var helpText: String {
        switch swatch {
        case .customWheel: "Custom…"
        case .color(let color): color.localizedName
        }
    }
}

/// Opens the colour panel for a tab's custom colour. Every change in the panel applies
/// to that tab live; closing the panel keeps the last colour.
@MainActor
final class TabCustomColorPicker: NSObject {
    static let shared = TabCustomColorPicker()

    private weak var window: TerminalWindow?

    func pick(for window: TerminalWindow) {
        let panel = NSColorPanel.shared
        // Detach first, so setting the starting colour doesn't recolour the previous tab.
        panel.setTarget(nil)
        panel.setAction(nil)
        self.window = window
        panel.showsAlpha = false
        panel.isContinuous = true
        if let start = window.tabColor.displayColor {
            panel.color = start
        }
        panel.setTarget(self)
        panel.setAction(#selector(colorDidChange(_:)))
        panel.orderFront(nil)
    }

    @objc private func colorDidChange(_ sender: NSColorPanel) {
        guard let rgb = TerminalTabColor.RGB(sender.color) else { return }
        window?.tabColor = .custom(rgb)
    }
}
