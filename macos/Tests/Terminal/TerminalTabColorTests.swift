import AppKit
import Foundation
import Testing
@testable import Termi

@Suite
struct TerminalTabColorCodableTests {
    private struct Box: Codable, Equatable {
        let tabColor: TerminalTabColor?
    }

    private func roundTrip(_ color: TerminalTabColor) throws -> TerminalTabColor? {
        let data = try JSONEncoder().encode(Box(tabColor: color))
        return try JSONDecoder().decode(Box.self, from: data).tabColor
    }

    @Test func presetsRoundTripAsTheirOldInt() throws {
        for (rawValue, preset) in TerminalTabColor.presets.enumerated() {
            #expect(try roundTrip(preset) == preset)
            let data = try JSONEncoder().encode(preset)
            #expect(String(bytes: data, encoding: .utf8) == "\(rawValue)")
        }
    }

    @Test func oldIntValuesDecodeToTheSamePresets() throws {
        let old = Data(#"{"tabColor": 4}"#.utf8)
        #expect(try JSONDecoder().decode(Box.self, from: old).tabColor == .red)
        let teal = Data(#"{"tabColor": 8}"#.utf8)
        #expect(try JSONDecoder().decode(Box.self, from: teal).tabColor == .teal)
        let graphite = try PropertyListEncoder().encode(["tabColor": 9])
        #expect(try PropertyListDecoder().decode(Box.self, from: graphite).tabColor == .graphite)
    }

    @Test func unknownIntDecodesAsNoColour() throws {
        let data = Data(#"{"tabColor": 99}"#.utf8)
        #expect(try JSONDecoder().decode(Box.self, from: data).tabColor == TerminalTabColor.none)
    }

    @Test func customRoundTrips() throws {
        let custom = TerminalTabColor.custom(.init(red: 0.2, green: 0.4, blue: 0.6))
        #expect(try roundTrip(custom) == custom)
        let data = try PropertyListEncoder().encode(Box(tabColor: custom))
        #expect(try PropertyListDecoder().decode(Box.self, from: data).tabColor == custom)
    }

    @Test func customComponentsAreClampedAndSRGB() throws {
        let rgb = TerminalTabColor.RGB(red: 1.5, green: -1, blue: 0.5)
        #expect(rgb == .init(red: 1, green: 0, blue: 0.5))
        let fromColor = try #require(TerminalTabColor.RGB(NSColor(srgbRed: 0.1, green: 0.2, blue: 0.3, alpha: 1)))
        #expect(abs(fromColor.red - 0.1) < 0.001 && abs(fromColor.blue - 0.3) < 0.001)
        #expect(TerminalTabColor.custom(rgb).displayColor != nil)
        #expect(TerminalTabColor.custom(rgb).presetRawValue == nil)
    }
}

@Suite @MainActor
struct TabColorPaletteTests {
    @Test func paletteIsOneRowOfPresetsEndingWithTheColourWheel() {
        let swatches = TabColorMenuView.palette(selected: .red)
        #expect(swatches.last == .customWheel)
        #expect(swatches.dropLast() == TabColorMenuView.presetOrder.map(PaletteSwatch.color)[...])
        #expect(TabColorMenuView.presetOrder.allSatisfy { TerminalTabColor.presets.contains($0) })
    }

    @Test func customSwatchShowsTheTabsCustomColour() {
        let custom = TerminalTabColor.custom(.init(red: 0.9, green: 0.3, blue: 0.1))
        let swatches = TabColorMenuView.palette(selected: custom)
        #expect(swatches.last == .color(custom))
        #expect(!swatches.contains(.customWheel))
    }

    @Test func customSwatchShowsAPresetNoLongerOffered() {
        #expect(TabColorMenuView.palette(selected: .pink).last == .color(.pink))
    }
}
