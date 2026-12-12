import Foundation
import Cocoa
import SwiftUI
import TermiKit

extension TerminalController {
    // MARK: First Responder

    @IBAction func newWindow(_ sender: Any?) {
        guard let surface = focusedSurface?.surface else { return }
        termi.newWindow(surface: surface)
    }

    @IBAction func newTab(_ sender: Any?) {
        guard let surface = focusedSurface?.surface else { return }
        termi.newTab(surface: surface)
    }

    @IBAction func closeTab(_ sender: Any?) {
        guard let window = window else { return }
        guard window.tabGroup?.windows.count ?? 0 > 1 else {
            closeWindow(sender)
            return
        }

        guard surfaceTree.contains(where: { $0.needsConfirmQuit }) else {
            closeTabImmediately()
            return
        }

        Task {
            guard await confirmClose(
                messageText: "Close Tab?",
                informativeText: "The terminal still has a running process. If you close the tab the process will be killed."
            ) else { return }
            self.closeTabImmediately()
        }
    }

    @IBAction func closeOtherTabs(_ sender: Any?) {
        guard let window = window else { return }
        guard let tabGroup = window.tabGroup else { return }

        // If we only have one window then we have no other tabs to close
        guard tabGroup.windows.count > 1 else { return }

        // Check if we have to confirm close.
        guard tabGroup.windows.contains(where: { window in
            // Ignore ourself
            if window == self.window { return false }

            // Ignore non-terminals
            guard let controller = window.windowController as? TerminalController else {
                return false
            }

            // Check if any surfaces require confirmation
            return controller.surfaceTree.contains(where: { $0.needsConfirmQuit })
        }) else {
            self.closeOtherTabsImmediately()
            return
        }

        Task {
            guard await confirmClose(
                messageText: "Close Other Tabs?",
                informativeText: "At least one other tab still has a running process. If you close the tab the process will be killed."
            ) else { return }
            self.closeOtherTabsImmediately()
        }
    }

    @IBAction func closeTabsOnTheRight(_ sender: Any?) {
        guard let window = window else { return }
        guard let tabGroup = window.tabGroup else { return }
        guard let currentIndex = tabGroup.windows.firstIndex(of: window) else { return }

        let tabsToClose = tabGroup.windows.enumerated().filter { $0.offset > currentIndex }
        guard !tabsToClose.isEmpty else { return }

        let needsConfirm = tabsToClose.contains { (_, candidate) in
            guard let controller = candidate.windowController as? TerminalController else {
                return false
            }

            return controller.surfaceTree.contains(where: { $0.needsConfirmQuit })
        }

        if !needsConfirm {
            self.closeTabsOnTheRightImmediately()
            return
        }

        Task {
            guard await confirmClose(
                messageText: "Close Tabs on the Right?",
                informativeText: "At least one tab to the right still has a running process. If you close the tab the process will be killed."
            ) else { return }
            self.closeTabsOnTheRightImmediately()
        }
    }

    @IBAction func returnToDefaultSize(_ sender: Any?) {
        guard let window, let defaultSize else { return }
        defaultSize.apply(to: window)
    }

    /// Resize the window so that the given surface is the given size, keeping
    /// any zero dimension as is. This is only done if the surface is the only
    /// terminal in the window, since otherwise it would resize other terminals
    /// (including other tabs, which share the window frame).
    func resizeWindow(_ surfaceView: Termi.SurfaceView, to size: NSSize) -> Bool {
        guard let window,
              let screen = window.screen ?? NSScreen.main,
              case .leaf(let view) = surfaceTree.root, view == surfaceView,
              !surfaceView.inspectorVisible,
              (window.tabGroup?.windows.count ?? 1) == 1,
              !(fullscreenStyle?.isFullscreen ?? false) else { return false }

        // Resize the window by the change in surface size so the titlebar and
        // any other views are accounted for.
        let dw = size.width > 0 ? size.width - surfaceView.frame.width : 0
        let dh = size.height > 0 ? size.height - surfaceView.frame.height : 0

        // Clamp to the screen first so the terminal is only resized once, and
        // keep the top-left corner in place (the origin is the bottom-left).
        let visible = screen.visibleFrame
        var frame = window.frame
        frame.size.width = min(frame.width + dw, visible.width)
        frame.size.height = min(frame.height + dh, visible.height)
        frame.origin.y = window.frame.maxY - frame.height
        window.setFrame(frame, display: true)
        window.constrainToScreen()
        return true
    }

    func reviewWindows(_ controllers: [TerminalController], window: NSWindow) async {
        for controller in controllers {
            let confirmed = await controller.confirmClose(
                messageText: "Close Window?",
                informativeText: "All terminal sessions in this window will be terminated.",
            )

            if confirmed {
                // Close this tab
                controller.closeTabImmediately()
                continue
            } else {
                // Cancel the review
                return
            }
        }
    }

    @IBAction func toggleTermiFullScreen(_ sender: Any?) {
        guard let surface = focusedSurface?.surface else { return }
        termi.toggleFullscreen(surface: surface)
    }

    @IBAction func toggleTerminalInspector(_ sender: Any?) {
        guard let surface = focusedSurface?.surface else { return }
        termi.toggleTerminalInspector(surface: surface)
    }
}
