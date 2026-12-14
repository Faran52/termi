import AppKit

/// A tab's colour: one of the palette's presets, or a custom colour picked in the colour panel.
enum TerminalTabColor: Hashable, Sendable {
    case none
    case blue
    case purple
    case pink
    case red
    case orange
    case yellow
    case green
    case teal
    case graphite
    case brown
    case custom(RGB)

    /// An sRGB colour with components in 0...1.
    struct RGB: Hashable, Codable, Sendable {
        let red: Double
        let green: Double
        let blue: Double

        init(red: Double, green: Double, blue: Double) {
            self.red = min(max(red, 0), 1)
            self.green = min(max(green, 0), 1)
            self.blue = min(max(blue, 0), 1)
        }

        init?(_ color: NSColor) {
            guard let srgb = color.usingColorSpace(.sRGB) else { return nil }
            self.init(red: srgb.redComponent, green: srgb.greenComponent, blue: srgb.blueComponent)
        }

        var nsColor: NSColor {
            NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        }
    }

    /// The presets in their stored order: a preset's index is the Int it was saved as,
    /// so new presets go at the end.
    static let presets: [TerminalTabColor] = [
        .none, .blue, .purple, .pink, .red, .orange, .yellow, .green, .teal, .graphite, .brown,
    ]

    /// The preset saved as `rawValue`, or nil for an unknown value.
    init?(presetRawValue rawValue: Int) {
        guard Self.presets.indices.contains(rawValue) else { return nil }
        self = Self.presets[rawValue]
    }

    /// The Int a preset is saved as; nil for a custom colour.
    var presetRawValue: Int? {
        Self.presets.firstIndex(of: self)
    }

    var isCustom: Bool {
        if case .custom = self { return true }
        return false
    }

    var localizedName: String {
        switch self {
        case .none: "None"
        case .blue: "Blue"
        case .purple: "Purple"
        case .pink: "Pink"
        case .red: "Red"
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .teal: "Teal"
        case .graphite: "Graphite"
        case .brown: "Brown"
        case .custom: "Custom"
        }
    }

    var displayColor: NSColor? {
        switch self {
        case .none: nil
        case .blue: .systemBlue
        case .purple: .systemPurple
        case .pink: .systemPink
        case .red: .systemRed
        case .orange: .systemOrange
        case .yellow: .systemYellow
        case .green: .systemGreen
        case .teal: .systemMint
        case .graphite: .systemGray
        case .brown: .systemBrown
        case .custom(let rgb): rgb.nsColor
        }
    }
}

// MARK: - Codable

/// Presets are saved as their Int (as before custom colours existed, so old saved
/// state still decodes); a custom colour as `{"custom": {"red", "green", "blue"}}`.
extension TerminalTabColor: Codable {
    private enum CodingKeys: String, CodingKey {
        case custom
    }

    init(from decoder: any Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let rawValue = try? container.decode(Int.self) {
            // A preset from a newer version shows as no colour rather than failing the restore.
            self = Self(presetRawValue: rawValue) ?? .none
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self = .custom(try container.decode(RGB.self, forKey: .custom))
    }

    func encode(to encoder: any Encoder) throws {
        if case .custom(let rgb) = self {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(rgb, forKey: .custom)
        } else {
            var container = encoder.singleValueContainer()
            try container.encode(presetRawValue ?? 0)
        }
    }
}
