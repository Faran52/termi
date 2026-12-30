import AppKit
import TermiKit

/// Action handlers for windows and tabs: opening, closing, moving, sizing.
extension Termi.App {
    static func newWindow(_ app: termi_app_t, target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            NotificationCenter.default.post(Termi.Message.NewWindow(surface: nil, config: nil))

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.NewWindow(surface: surfaceView, config: Termi.SurfaceConfiguration(from: termi_surface_inherited_config(surface, TERMI_SURFACE_CONTEXT_WINDOW))), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func newTab(_ app: termi_app_t, target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            NotificationCenter.default.post(Termi.Message.NewTab(surface: nil, config: nil))

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let appState = self.appState(fromView: surfaceView) else { return }
            guard appState.config.windowDecorations else {
                let alert = NSAlert()
                alert.messageText = "Tabs are disabled"
                alert.informativeText = "Enable window decorations to use tabs"
                alert.addButton(withTitle: "OK")
                alert.alertStyle = .warning
                _ = alert.runModal()
                return
            }

            NotificationCenter.default.post(Termi.Message.NewTab(surface: surfaceView, config: Termi.SurfaceConfiguration(from: termi_surface_inherited_config(surface, TERMI_SURFACE_CONTEXT_TAB))), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func presentTerminal(
        _ app: termi_app_t,
        target: termi_target_s
    ) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            return false

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }

            NotificationCenter.default.post(Termi.Message.PresentTerminal(surface: surfaceView), subject: surfaceView)
            return true

        default:
            assertionFailure()
            return false
        }
    }

    static func closeTab(_ app: termi_app_t, target: termi_target_s, mode: termi_action_close_tab_mode_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("close tabs does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            switch mode {
            case TERMI_ACTION_CLOSE_TAB_MODE_THIS:
                NotificationCenter.default.post(Termi.Message.CloseTab(surface: surfaceView), subject: surfaceView)
                return

            case TERMI_ACTION_CLOSE_TAB_MODE_OTHER:
                NotificationCenter.default.post(Termi.Message.CloseOtherTabs(surface: surfaceView), subject: surfaceView)
                return

            case TERMI_ACTION_CLOSE_TAB_MODE_RIGHT:
                NotificationCenter.default.post(Termi.Message.CloseTabsOnTheRight(surface: surfaceView), subject: surfaceView)
                return

            default:
                assertionFailure()
            }

        default:
            assertionFailure()
        }
    }

    static func closeWindow(_ app: termi_app_t, target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("close window does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            NotificationCenter.default.post(Termi.Message.CloseWindow(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func closeAllWindows(_ app: termi_app_t, target: termi_target_s) {
        guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.closeAllWindows(nil)
    }

    static func toggleFullscreen(
        _ app: termi_app_t,
        target: termi_target_s,
        mode raw: termi_action_fullscreen_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle fullscreen does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let mode = FullscreenMode.from(termi: raw) else {
                Termi.logger.warning("unknown fullscreen mode raw=\(raw.rawValue, privacy: .public)")
                return
            }
            NotificationCenter.default.post(Termi.Message.ToggleFullscreen(surface: surfaceView, mode: mode), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func toggleMaximize(
        _ app: termi_app_t,
        target: termi_target_s
    ) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle maximize does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.ToggleMaximize(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func toggleVisibility(
        _ app: termi_app_t,
        target: termi_target_s
    ) {
        guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.toggleVisibility(self)
    }

    static func moveTab(
        _ app: termi_app_t,
        target: termi_target_s,
        move: termi_action_move_tab_s) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("move tab does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }

                // See gotoTab for notes on this check.
                guard (surfaceView.window?.tabGroup?.windows.count ?? 0) > 1 else { return false }

                NotificationCenter.default.post(Termi.Message.MoveTab(surface: surfaceView, action: Termi.Action.MoveTab(c: move)), subject: surfaceView)

            default:
                assertionFailure()
            }

            return true
    }

    static func moveTabToNewWindow(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("move tab to new window does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }

                // See gotoTab for notes on this check. A lone tab is already
                // a window of its own, so there is nothing to move.
                guard (surfaceView.window?.tabGroup?.windows.count ?? 0) > 1 else { return false }

                surfaceView.window?.moveTabToNewWindow(nil)

            default:
                assertionFailure()
            }

            return true
    }

    static func gotoTab(
        _ app: termi_app_t,
        target: termi_target_s,
        tab: termi_action_goto_tab_e) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("goto tab does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }

                // Similar to goto_split (see comment there) about our performability,
                // we should make this more accurate later.
                guard (surfaceView.window?.tabGroup?.windows.count ?? 0) > 1 else { return false }

                NotificationCenter.default.post(Termi.Message.GotoTab(surface: surfaceView, tab: tab), subject: surfaceView)

            default:
                assertionFailure()
            }

            return true
    }

    static func gotoWindow(
        _ app: termi_app_t,
        target: termi_target_s,
        direction: termi_action_goto_window_e
    ) -> Bool {
        // Collect candidate windows: visible terminal windows that are either
        // standalone or the currently selected tab in their tab group. This
        // treats each native tab group as a single "window" for navigation
        // purposes, since goto_tab handles per-tab navigation.
        let candidates: [NSWindow] = NSApplication.shared.windows.filter { window in
            guard window.windowController is BaseTerminalController else { return false }
            guard window.isVisible, !window.isMiniaturized else { return false }
            // For native tabs, only include the selected tab in each group
            if let group = window.tabGroup, group.selectedWindow !== window {
                return false
            }
            return true
        }

        // Need at least two windows to navigate between
        guard candidates.count > 1 else { return false }

        // Find starting index from the current key/main window
        let startIndex = candidates.firstIndex(where: { $0.isKeyWindow })
            ?? candidates.firstIndex(where: { $0.isMainWindow })
            ?? 0

        let step: Int
        switch direction {
        case TERMI_GOTO_WINDOW_NEXT:
            step = 1
        case TERMI_GOTO_WINDOW_PREVIOUS:
            step = -1
        default:
            return false
        }

        // Iterate with wrap-around until we find a valid window or return to start
        let count = candidates.count
        var index = (startIndex + step + count) % count

        while index != startIndex {
            let candidate = candidates[index]
            if candidate.isVisible, !candidate.isMiniaturized {
                candidate.makeKeyAndOrderFront(nil)
                // Also focus the terminal surface within the window
                if let controller = candidate.windowController as? BaseTerminalController,
                   let surface = controller.focusedSurface {
                    Termi.moveFocus(to: surface)
                }
                return true
            }
            index = (index + step + count) % count
        }

        return false
    }

    static func toggleFloatWindow(
        _ app: termi_app_t,
        target: termi_target_s,
        mode mode_raw: termi_action_float_window_e
    ) {
        guard let mode = Termi.SetFloatWIndow.from(mode_raw) else { return }

        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle float window does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let window = surfaceView.window as? TerminalWindow else { return }

            switch mode {
            case .on:
                window.level = .floating

            case .off:
                window.level = .normal

            case .toggle:
                window.level = window.level == .floating ? .normal : .floating
            }

            if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
                appDelegate.syncFloatOnTopMenu(window)
            }

        default:
            assertionFailure()
        }
    }

    static func toggleBackgroundOpacity(
        _ app: termi_app_t,
        target: termi_target_s
    ) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle background opacity does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface,
                let surfaceView = self.surfaceView(from: surface),
                let controller = surfaceView.window?.windowController as? BaseTerminalController else { return }

            controller.toggleBackgroundOpacity()

        default:
            assertionFailure()
        }
    }

    static func toggleQuickTerminal(
        _ app: termi_app_t,
        target: termi_target_s
    ) {
        guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.toggleQuickTerminal(self)
    }

    static func setInitialSize(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_initial_size_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("initial size does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            surfaceView.initialSize = NSSize(width: Double(v.width), height: Double(v.height))

        default:
            assertionFailure()
        }
    }

    static func resetWindowSize(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("reset window size does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.ResetWindowSize(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func resizeWindow(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_resize_window_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("resize window does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            guard let controller = surfaceView.window?.windowController as? TerminalController else { return false }
            return controller.resizeWindow(
                surfaceView,
                to: NSSize(width: Double(v.width), height: Double(v.height))
            )

        default:
            assertionFailure()
            return false
        }
    }

    static func setCellSize(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_cell_size_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("mouse over link does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            let backingSize = NSSize(width: Double(v.width), height: Double(v.height))
            Task { @MainActor [weak surfaceView] in
                guard let surfaceView else { return }
                surfaceView.cellSize = surfaceView.convertFromBacking(backingSize)
            }

        default:
            assertionFailure()
        }
    }
}
