import AppKit
import Testing
@testable import Termi

@Suite @MainActor
struct TabColorMarkViewTests {
    @Test func hiddenWithoutAColour() {
        let mark = TabColorMarkView()
        #expect(mark.isHidden)
        mark.color = .systemRed
        #expect(!mark.isHidden)
        mark.color = nil
        #expect(mark.isHidden)
    }

    @Test func isASmallFixedSizeDot() {
        let size = TabColorMarkView().intrinsicContentSize
        #expect(size.width == TabColorMarkView.diameter && size.height == TabColorMarkView.diameter)
    }
}
