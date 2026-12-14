import AppKit
import Testing
@testable import Termi

@Suite
struct NewTabTitlebarAccessoryTests {
    @Test func showsWithOneTabAndNoTabBar() {
        #expect(NewTabTitlebarAccessory.isShown(hasTitlebar: true, supported: true, tabBarVisible: false))
    }

    @Test func hidesOnceMacOSShowsItsTabBar() {
        #expect(!NewTabTitlebarAccessory.isShown(hasTitlebar: true, supported: true, tabBarVisible: true))
    }

    @Test func hiddenTitlebarStyleShowsNoButton() {
        #expect(!NewTabTitlebarAccessory.isShown(hasTitlebar: true, supported: false, tabBarVisible: false))
    }

    @Test func windowWithoutDecorationsShowsNoButton() {
        #expect(!NewTabTitlebarAccessory.isShown(hasTitlebar: false, supported: true, tabBarVisible: false))
    }

    @MainActor
    @Test func sitsAtTheRightEndAndRunsItsAction() throws {
        var opened = 0
        let accessory = NewTabTitlebarAccessory { opened += 1 }
        #expect(accessory.layoutAttribute == .right)
        let button = try #require(accessory.view.subviews.first as? NSButton)
        #expect(button.toolTip == "New Tab (⌘T)")
        button.performClick(nil)
        #expect(opened == 1)
    }
}
