import AppKit
import Testing
@testable import Termi

@Suite @MainActor
struct TabColorDotTests {
    @Test func dotIsInTheTabColourAndSmallerThanTheTitle() {
        let titleFont = NSFont.systemFont(ofSize: 13)
        let dot = TerminalWindow.tabColorDot(color: .systemPurple, titleFont: titleFont)

        #expect(dot.string == "●\u{2009}")
        let attributes = dot.attributes(at: 0, effectiveRange: nil)
        #expect(attributes[.foregroundColor] as? NSColor == .systemPurple)
        let dotFont = attributes[.font] as? NSFont
        #expect((dotFont?.pointSize ?? 99) < titleFont.pointSize)
    }
}
