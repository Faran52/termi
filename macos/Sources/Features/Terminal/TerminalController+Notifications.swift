import Foundation
import Cocoa
import SwiftUI
import TermiKit

extension TerminalController {
    // MARK: - Notifications

    func onMoveTab(_ message: Termi.Message.MoveTab) {
        let target = message.surface
        guard target == self.focusedSurface else { return }
        guard let window = self.window else { return }

        // Get the move action
        let action = message.action
        guard action.amount != 0 else { return }

        // Determine our current selected index
        guard let windowController = window.windowController else { return }
        guard let tabGroup = windowController.window?.tabGroup else { return }
        guard let selectedWindow = tabGroup.selectedWindow else { return }
        let tabbedWindows = tabGroup.windows
        guard tabbedWindows.count > 0 else { return }
        guard let selectedIndex = tabbedWindows.firstIndex(where: { $0 == selectedWindow }) else { return }

        // Determine the final index we want to insert our tab
        let finalIndex: Int
        if action.amount < 0 {
            finalIndex = selectedIndex - min(selectedIndex, -action.amount)
        } else {
            let remaining: Int = tabbedWindows.count - 1 - selectedIndex
            finalIndex = selectedIndex + min(remaining, action.amount)
        }

        // If our index is the same we do nothing
        guard finalIndex != selectedIndex else { return }

        // Get our target window
        let targetWindow = tabbedWindows[finalIndex]

        // Moving tabs on macOS 26 RC causes very nasty visual glitches in the titlebar tabs.
        // I believe this is due to messed up constraints for our hacky tab bar. I'd like to
        // find a better workaround. For now, this improves things dramatically.
        //
        // Reproduction: titlebar tabs, create two tabs, "move tab left"
        if window is TitlebarTabsTahoeTerminalWindow {
            // Move the tabs we pass over to the other side of our tab
            // instead of moving our tab: removing the selected tab makes
            // AppKit briefly show a neighbor.
            if action.amount < 0 {
                for passed in tabbedWindows[finalIndex..<selectedIndex].reversed() {
                    tabGroup.removeWindow(passed)
                    selectedWindow.addTabbedWindowSafely(passed, ordered: .above)
                }
            } else {
                for passed in tabbedWindows[(selectedIndex + 1)...finalIndex] {
                    tabGroup.removeWindow(passed)
                    selectedWindow.addTabbedWindowSafely(passed, ordered: .below)
                }
            }

            return
        }

        // Begin a group of window operations to minimize visual updates
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0

        // Remove and re-add the window in the correct position
        tabGroup.removeWindow(selectedWindow)
        targetWindow.addTabbedWindowSafely(selectedWindow, ordered: action.amount < 0 ? .below : .above)

        // Ensure our window remains selected
        selectedWindow.makeKey()

        NSAnimationContext.endGrouping()
    }

    func onGotoTab(_ message: Termi.Message.GotoTab) {
        let target = message.surface
        guard target == self.focusedSurface else { return }
        guard let window = self.window else { return }

        // Get the tab index from the notification
        let tabIndex: Int32 = message.tab.rawValue

        guard let windowController = window.windowController else { return }
        guard let tabGroup = windowController.window?.tabGroup else { return }
        let tabbedWindows = tabGroup.windows

        // This will be the index we want to actual go to
        let finalIndex: Int

        // An index that is invalid is used to signal some special values.
        if tabIndex <= 0 {
            guard let selectedWindow = tabGroup.selectedWindow else { return }
            guard let selectedIndex = tabbedWindows.firstIndex(where: { $0 == selectedWindow }) else { return }

            if tabIndex == TERMI_GOTO_TAB_PREVIOUS.rawValue {
                if selectedIndex == 0 {
                    finalIndex = tabbedWindows.count - 1
                } else {
                    finalIndex = selectedIndex - 1
                }
            } else if tabIndex == TERMI_GOTO_TAB_NEXT.rawValue {
                if selectedIndex == tabbedWindows.count - 1 {
                    finalIndex = 0
                } else {
                    finalIndex = selectedIndex + 1
                }
            } else if tabIndex == TERMI_GOTO_TAB_LAST.rawValue {
                finalIndex = tabbedWindows.count - 1
            } else {
                return
            }
        } else {
            // The configured value is 1-indexed.
            guard tabIndex >= 1 else { return }

            // If our index is outside our boundary then we use the max
            finalIndex = min(Int(tabIndex - 1), tabbedWindows.count - 1)
        }

        guard finalIndex >= 0 else { return }
        let targetWindow = tabbedWindows[finalIndex]
        targetWindow.makeKeyAndOrderFront(nil)
    }

    func onCloseTab(_ message: Termi.Message.CloseTab) {
        let target = message.surface
        guard surfaceTree.contains(target) else { return }
        closeTab(self)
    }

    func onCloseOtherTabs(_ message: Termi.Message.CloseOtherTabs) {
        let target = message.surface
        guard surfaceTree.contains(target) else { return }
        closeOtherTabs(self)
    }

    func onCloseTabsOnTheRight(_ message: Termi.Message.CloseTabsOnTheRight) {
        let target = message.surface
        guard surfaceTree.contains(target) else { return }
        closeTabsOnTheRight(self)
    }

    func onCloseWindow(_ message: Termi.Message.CloseWindow) {
        let target = message.surface
        guard surfaceTree.contains(target) else { return }
        closeWindow(self)
    }

    func onResetWindowSize(_ message: Termi.Message.ResetWindowSize) {
        let target = message.surface
        guard surfaceTree.contains(target) else { return }
        returnToDefaultSize(nil)
    }

    func onToggleFullscreen(_ message: Termi.Message.ToggleFullscreen) {
        let target = message.surface
        guard target == self.focusedSurface else { return }

        // Get the fullscreen mode we want to toggle
        toggleFullscreen(mode: message.mode)
    }

    struct DerivedConfig {
        let backgroundColor: Color
        let macosWindowButtons: Termi.MacOSWindowButtons
        let macosTitlebarStyle: Termi.Config.MacOSTitlebarStyle
        let maximize: Bool
        let windowPositionX: Int16?
        let windowPositionY: Int16?

        init() {
            self.backgroundColor = Color(NSColor.windowBackgroundColor)
            self.macosWindowButtons = .visible
            self.macosTitlebarStyle = .default
            self.maximize = false
            self.windowPositionX = nil
            self.windowPositionY = nil
        }

        init(_ config: Termi.Config) {
            self.backgroundColor = config.backgroundColor
            self.macosWindowButtons = config.macosWindowButtons
            self.macosTitlebarStyle = config.macosTitlebarStyle
            self.maximize = config.maximize
            self.windowPositionX = config.windowPositionX
            self.windowPositionY = config.windowPositionY
        }
    }
}
