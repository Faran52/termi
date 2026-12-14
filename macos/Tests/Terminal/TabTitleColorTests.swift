import AppKit
import Testing
@testable import Termi

@Suite @MainActor
struct TabTitleColorTests {
    private func hsb(_ color: NSColor) -> (h: CGFloat, s: CGFloat, b: CGFloat) {
        let srgb = color.usingColorSpace(.sRGB)!
        return (srgb.hueComponent, srgb.saturationComponent, srgb.brightnessComponent)
    }

    @Test func selectedTabKeepsTheSwatchColour() {
        #expect(TabTitleColor.color(for: .systemRed, selected: true) == .systemRed)
    }

    @Test func darkCompensationIsBrighterAndMoreSaturatedWithTheSameHue() {
        let base = NSColor(srgbRed: 0.19, green: 0.82, blue: 0.35, alpha: 1)
        let out = hsb(TabTitleColor.compensated(base, dark: true))
        let source = hsb(base)
        #expect(abs(out.h - source.h) < 0.001)
        #expect(out.s > source.s)
        #expect(out.b == 1)
    }

    @Test func lightCompensationIsDeeperWithTheSameHue() {
        let base = NSColor(srgbRed: 1, green: 0.8, blue: 0, alpha: 1)
        let out = hsb(TabTitleColor.compensated(base, dark: false))
        #expect(abs(out.h - hsb(base).h) < 0.001)
        #expect(out.b <= TabTitleColor.lightMaxBrightness + 0.001)
    }

    @Test func greysStayGrey() {
        let grey = NSColor(srgbRed: 0.55, green: 0.55, blue: 0.57, alpha: 1)
        let out = hsb(TabTitleColor.compensated(grey, dark: true))
        #expect(out.s < 0.1)
    }

    @Test func unselectedColourResolvesPerAppearance() throws {
        let dynamic = TabTitleColor.color(for: .systemRed, selected: false)
        var dark = NSColor.clear
        var light = NSColor.clear
        try #require(NSAppearance(named: .darkAqua)).performAsCurrentDrawingAppearance {
            dark = dynamic.usingColorSpace(.sRGB)!
        }
        try #require(NSAppearance(named: .aqua)).performAsCurrentDrawingAppearance {
            light = dynamic.usingColorSpace(.sRGB)!
        }
        #expect(dark.brightnessComponent > light.brightnessComponent)
        // Contrast: dark appearance's colour is lighter, light appearance's deeper, than the swatch.
        #expect(dark.brightnessComponent >= 0.99)
        #expect(light.brightnessComponent <= TabTitleColor.lightMaxBrightness + 0.001)
    }
}
