import AppKit

/// The colour for a coloured tab title and its dot.
///
/// macOS draws the titles of the tabs that aren't selected faint: measured on macOS 27, about
/// 30% of the title colour over the tab bar, so no title colour gets an unselected title above
/// about 0.53 per channel in dark appearance or below about 0.69 in light. Within that range an
/// unselected tab reads closest to its swatch when its colour is the swatch's hue at full
/// saturation, as bright as possible in dark appearance and somewhat deeper in light appearance
/// (where pale colours like yellow would otherwise vanish into the bar).
enum TabTitleColor {
    /// `base` for the selected tab; for the others, a colour that compensates for the dimming,
    /// worked out for the appearance the title is drawn in.
    static func color(for base: NSColor, selected: Bool) -> NSColor {
        guard !selected else { return base }
        return NSColor(name: nil) { appearance in
            var resolved = base
            appearance.performAsCurrentDrawingAppearance {
                resolved = base.usingColorSpace(.sRGB) ?? base
            }
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return compensated(resolved, dark: isDark)
        }
    }

    /// Light appearance keeps brightness at or below this, for contrast with the light tab bar.
    static let lightMaxBrightness: CGFloat = 0.8

    /// The swatch's hue with its saturation pushed up (greys stay grey) and its brightness
    /// raised to full in dark appearance, capped at `lightMaxBrightness` in light appearance.
    static func compensated(_ color: NSColor, dark: Bool) -> NSColor {
        guard let srgb = color.usingColorSpace(.sRGB) else { return color }
        let saturation = srgb.saturationComponent
        let boosted = 1 - (1 - saturation) * (1 - saturation)
        let brightness = dark ? 1 : min(srgb.brightnessComponent, lightMaxBrightness)
        return NSColor(
            colorSpace: .sRGB,
            hue: srgb.hueComponent,
            saturation: boosted,
            brightness: brightness,
            alpha: srgb.alphaComponent
        )
    }
}
