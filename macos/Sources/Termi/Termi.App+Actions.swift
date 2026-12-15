import AppKit
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import TermiKit

extension Termi.App {
    // MARK: Actions (macOS)

    static func action(_ app: termi_app_t, target: termi_target_s, action: termi_action_s) -> Bool {
        // Make sure it a target we understand so all our action handlers can assert
        switch target.tag {
        case TERMI_TARGET_APP, TERMI_TARGET_SURFACE:
            break

        default:
            Termi.logger.warning("unknown action target=\(target.tag.rawValue, privacy: .public)")
            return false
        }

        // Termi.Action dispatch
        switch action.tag {
        case TERMI_ACTION_QUIT:
            quit(app)

        case TERMI_ACTION_NEW_WINDOW:
            newWindow(app, target: target)

        case TERMI_ACTION_NEW_TAB:
            newTab(app, target: target)

        case TERMI_ACTION_NEW_SPLIT:
            newSplit(app, target: target, direction: action.action.new_split)

        case TERMI_ACTION_CLOSE_TAB:
            closeTab(app, target: target, mode: action.action.close_tab_mode)

        case TERMI_ACTION_CLOSE_WINDOW:
            closeWindow(app, target: target)

        case TERMI_ACTION_TOGGLE_FULLSCREEN:
            toggleFullscreen(app, target: target, mode: action.action.toggle_fullscreen)

        case TERMI_ACTION_MOVE_TAB:
            return moveTab(app, target: target, move: action.action.move_tab)

        case TERMI_ACTION_MOVE_TAB_TO_NEW_WINDOW:
            return moveTabToNewWindow(app, target: target)

        case TERMI_ACTION_GOTO_TAB:
            return gotoTab(app, target: target, tab: action.action.goto_tab)

        case TERMI_ACTION_GOTO_SPLIT:
            return gotoSplit(app, target: target, direction: action.action.goto_split)

        case TERMI_ACTION_GOTO_WINDOW:
            return gotoWindow(app, target: target, direction: action.action.goto_window)

        case TERMI_ACTION_RESIZE_SPLIT:
            return resizeSplit(app, target: target, resize: action.action.resize_split)

        case TERMI_ACTION_EQUALIZE_SPLITS:
            equalizeSplits(app, target: target)

        case TERMI_ACTION_TOGGLE_SPLIT_ZOOM:
            return toggleSplitZoom(app, target: target)

        case TERMI_ACTION_INSPECTOR:
            controlInspector(app, target: target, mode: action.action.inspector)

        case TERMI_ACTION_RENDER_INSPECTOR:
            renderInspector(app, target: target)

        case TERMI_ACTION_EXPORT_TERMINAL_IO:
            return exportTerminalIO(app, target: target, v: action.action.export_terminal_io)

        case TERMI_ACTION_DESKTOP_NOTIFICATION:
            showDesktopNotification(app, target: target, n: action.action.desktop_notification)

        case TERMI_ACTION_SET_TITLE:
            setTitle(app, target: target, v: action.action.set_title)

        case TERMI_ACTION_SET_TAB_TITLE:
            return setTabTitle(app, target: target, v: action.action.set_tab_title)

        case TERMI_ACTION_PROMPT_TITLE:
            return promptTitle(app, target: target, v: action.action.prompt_title)

        case TERMI_ACTION_PWD:
            pwdChanged(app, target: target, v: action.action.pwd)

        case TERMI_ACTION_OPEN_CONFIG:
            openConfig(app)

        case TERMI_ACTION_FLOAT_WINDOW:
            toggleFloatWindow(app, target: target, mode: action.action.float_window)

        case TERMI_ACTION_SECURE_INPUT:
            toggleSecureInput(app, target: target, mode: action.action.secure_input)

        case TERMI_ACTION_MOUSE_SHAPE:
            setMouseShape(app, target: target, shape: action.action.mouse_shape)

        case TERMI_ACTION_MOUSE_VISIBILITY:
            setMouseVisibility(app, target: target, v: action.action.mouse_visibility)

        case TERMI_ACTION_MOUSE_OVER_LINK:
            setMouseOverLink(app, target: target, v: action.action.mouse_over_link)

        case TERMI_ACTION_INITIAL_SIZE:
            setInitialSize(app, target: target, v: action.action.initial_size)

        case TERMI_ACTION_RESET_WINDOW_SIZE:
            resetWindowSize(app, target: target)

        case TERMI_ACTION_RESIZE_WINDOW:
            return resizeWindow(app, target: target, v: action.action.resize_window)

        case TERMI_ACTION_CELL_SIZE:
            setCellSize(app, target: target, v: action.action.cell_size)

        case TERMI_ACTION_RENDERER_HEALTH:
            rendererHealth(app, target: target, v: action.action.renderer_health)

        case TERMI_ACTION_TOGGLE_COMMAND_PALETTE:
            toggleCommandPalette(app, target: target)

        case TERMI_ACTION_TOGGLE_MAXIMIZE:
            toggleMaximize(app, target: target)

        case TERMI_ACTION_TOGGLE_QUICK_TERMINAL:
            toggleQuickTerminal(app, target: target)

        case TERMI_ACTION_TOGGLE_VISIBILITY:
            toggleVisibility(app, target: target)

        case TERMI_ACTION_TOGGLE_BACKGROUND_OPACITY:
            toggleBackgroundOpacity(app, target: target)

        case TERMI_ACTION_KEY_SEQUENCE:
            keySequence(app, target: target, v: action.action.key_sequence)

        case TERMI_ACTION_KEY_TABLE:
            keyTable(app, target: target, v: action.action.key_table)

        case TERMI_ACTION_PROGRESS_REPORT:
            progressReport(app, target: target, v: action.action.progress_report)

        case TERMI_ACTION_CONFIG_CHANGE:
            configChange(app, target: target, v: action.action.config_change)

        case TERMI_ACTION_RELOAD_CONFIG:
            configReload(app, target: target, v: action.action.reload_config)

        case TERMI_ACTION_COLOR_CHANGE:
            colorChange(app, target: target, change: action.action.color_change)

        case TERMI_ACTION_RING_BELL:
            ringBell(app, target: target)

        case TERMI_ACTION_SELECTION_CHANGED:
            selectionChanged(app, target: target)

        case TERMI_ACTION_READONLY:
            setReadonly(app, target: target, v: action.action.readonly)

        case TERMI_ACTION_CHECK_FOR_UPDATES:
            checkForUpdates(app)

        case TERMI_ACTION_OPEN_URL:
            return openURL(action.action.open_url, target: target)

        case TERMI_ACTION_UNDO:
            return undo(app, target: target)

        case TERMI_ACTION_REDO:
            return redo(app, target: target)

        case TERMI_ACTION_SCROLLBAR:
            scrollbar(app, target: target, v: action.action.scrollbar)

        case TERMI_ACTION_CLOSE_ALL_WINDOWS:
            closeAllWindows(app, target: target)

        case TERMI_ACTION_START_SEARCH:
            startSearch(app, target: target, v: action.action.start_search)

        case TERMI_ACTION_END_SEARCH:
            return endSearch(app, target: target)

        case TERMI_ACTION_SEARCH_TOTAL:
            searchTotal(app, target: target, v: action.action.search_total)

        case TERMI_ACTION_SEARCH_SELECTED:
            searchSelected(app, target: target, v: action.action.search_selected)

        case TERMI_ACTION_COMMAND_STARTED:
            commandStarted(app, target: target)

        case TERMI_ACTION_COMMAND_FINISHED:
            commandFinished(app, target: target, v: action.action.command_finished)

        case TERMI_ACTION_PRESENT_TERMINAL:
            return presentTerminal(app, target: target)

        case TERMI_ACTION_SHOW_CHILD_EXITED:
            return showChildExited(app, target: target, v: action.action.child_exited)

        case TERMI_ACTION_COPY_TITLE_TO_CLIPBOARD:
            return copyTitleToClipboard(app, target: target)

        default:
            Termi.logger.warning("unknown action action=\(action.tag.rawValue, privacy: .public)")
            return false
        }

        // If we reached here then we assume performed since all unknown actions
        // are captured in the switch and return false.
        return true
    }

    private static func quit(_ app: termi_app_t) {
        // We want to quit, start that process
        NSApplication.shared.terminate(nil)
    }

    private static func checkForUpdates(
        _ app: termi_app_t
    ) {
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
            appDelegate.checkForUpdates(nil)
        }
    }

    static func openURL(
        _ v: termi_action_open_url_s,
        target: termi_target_s
    ) -> Bool {
        let action = Termi.Action.OpenURL(c: v)

        // OSC 8 targets are producer-controlled terminal output. Keep them
        // out of the unrestricted generic opener so unsafe local files and
        // deceptive targets cannot reach Launch Services directly.
        if action.kind == .osc8 {
            return openUntrustedURL(action.url)
        }

        // If the URL doesn't have a valid scheme we assume its a file path. The URL
        // initializer will gladly take invalid URLs (e.g. plain file paths) and turn
        // them into schema-less URLs, but these won't open properly in text editors.
        // See: upstream #8763
        let url: URL
        if let candidate = URL(string: action.url), candidate.scheme != nil {
            url = candidate
        } else {
            // Expand ~ to the user's home directory so that file paths
            // like ~/Documents/file.txt resolve correctly.
            let expandedPath = NSString(string: action.url).standardizingPath
            url = URL(filePath: expandedPath)
        }

        // Cmd+clicked Markdown files open in the viewer beside the terminal.
        if action.kind == .unknown || action.kind == .text,
           target.tag == TERMI_TARGET_SURFACE,
           let surface = target.target.surface,
           let surfaceView = self.surfaceView(from: surface),
           MarkdownViewer.canOpen(url) {
            surfaceView.showMarkdown(url)
            return true
        }

        // Unknown URLs are as untrusted as OSC 8 but may be plain paths,
        // which UntrustedURL rejects, so check the file URL built above.
        // Values with unsafe characters are passed unchanged so they are
        // rejected before percent-encoding hides them.
        if action.kind == .unknown {
            let hasScheme = URL(string: action.url)?.scheme != nil
            let target = hasScheme || UntrustedURL.containsUnsafeCharacters(action.url)
                ? action.url
                : url.absoluteString
            return openUntrustedURL(target)
        }

        switch action.kind {
        case .text:
            // Open with the default editor for `*.termi` file or just system text editor
            let editor = NSWorkspace.shared.defaultApplicationURL(forExtension: url.pathExtension) ?? NSWorkspace.shared.defaultTextEditor
            if let textEditor = editor {
                NSWorkspace.shared.open([url], withApplicationAt: textEditor, configuration: NSWorkspace.OpenConfiguration())
                return true
            }

        case .html:
            // The extension will be HTML and we do the right thing automatically.
            break

        case .osc8, .unknown:
            assertionFailure("Untrusted URLs must use the safe-opening policy")
            return true
        }

        // Open with the default application for the URL
        NSWorkspace.shared.open(url)
        return true
    }

    @discardableResult
    static func openUntrustedURL(_ value: String) -> Bool {
        let target = UntrustedURL(value)
        switch target.decision {
        case .allow(let url):
            _ = NSWorkspace.shared.open(url)

        case .confirm(let url):
            UntrustedURLAlert.presentConfirmation(
                for: url,
                displayString: target.displayString
            )

        case .deny(let reason):
            UntrustedURLAlert.presentBlock(
                reason: reason,
                displayString: target.displayString
            )
        }

        // Always report OSC 8 actions as handled. Returning false would
        // cause the core to retry with the unrestricted fallback opener.
        return true
    }

    private static func undo(_ app: termi_app_t, target: termi_target_s) -> Bool {
        let undoManager: UndoManager?
        switch target.tag {
        case TERMI_TARGET_APP:
            undoManager = (NSApp.delegate as? AppDelegate)?.undoManager

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            undoManager = surfaceView.undoManager

        default:
            assertionFailure()
            return false
        }

        guard let undoManager, undoManager.canUndo else { return false }
        undoManager.undo()
        return true
    }

    private static func redo(_ app: termi_app_t, target: termi_target_s) -> Bool {
        let undoManager: UndoManager?
        switch target.tag {
        case TERMI_TARGET_APP:
            undoManager = (NSApp.delegate as? AppDelegate)?.undoManager

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            undoManager = surfaceView.undoManager

        default:
            assertionFailure()
            return false
        }

        guard let undoManager, undoManager.canRedo else { return false }
        undoManager.redo()
        return true
    }

    private static func newWindow(_ app: termi_app_t, target: termi_target_s) {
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

    private static func newTab(_ app: termi_app_t, target: termi_target_s) {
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

    private static func newSplit(
        _ app: termi_app_t,
        target: termi_target_s,
        direction: termi_action_split_direction_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            // New split does nothing with an app target
            Termi.logger.warning("new split does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            NotificationCenter.default.post(Termi.Message.NewSplit(surface: surfaceView, direction: direction, config: Termi.SurfaceConfiguration(from: termi_surface_inherited_config(surface, TERMI_SURFACE_CONTEXT_SPLIT))), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func presentTerminal(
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

    private static func closeTab(_ app: termi_app_t, target: termi_target_s, mode: termi_action_close_tab_mode_e) {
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

    private static func closeWindow(_ app: termi_app_t, target: termi_target_s) {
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

    private static func closeAllWindows(_ app: termi_app_t, target: termi_target_s) {
        guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.closeAllWindows(nil)
    }

    private static func toggleFullscreen(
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

    private static func toggleCommandPalette(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle command palette does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.ToggleCommandPalette(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func toggleMaximize(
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

    private static func toggleVisibility(
        _ app: termi_app_t,
        target: termi_target_s
    ) {
        guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.toggleVisibility(self)
    }

    private static func ringBell(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            // Technically we could still request app attention here but there
            // are no known cases where the bell is rang with an app target so
            // I think its better to warn.
            Termi.logger.warning("ring bell does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.BellDidRing(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func selectionChanged(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("selection changed does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.SelectionDidChange(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func setReadonly(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_readonly_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set readonly does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.ReadonlyDidChange(surface: surfaceView, readonly: v == TERMI_READONLY_ON), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func moveTab(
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

    private static func moveTabToNewWindow(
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

    private static func gotoTab(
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

    private static func gotoSplit(
        _ app: termi_app_t,
        target: termi_target_s,
        direction: termi_action_goto_split_e) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("goto split does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                guard let controller = surfaceView.window?.windowController as? BaseTerminalController else { return false }

                // If the window has no splits, the action is not performable
                guard controller.surfaceTree.isSplit else { return false }

                // Convert the C API direction to our Swift type
                guard let splitDirection = Termi.SplitFocusDirection.from(direction: direction) else { return false }

                // Find the current node in the tree
                guard let targetNode = controller.surfaceTree.root?.node(view: surfaceView) else { return false }

                // Check if a split actually exists in the target direction before
                // returning true. This ensures performable keybinds only consume
                // the key event when we actually perform navigation.
                let focusDirection: SplitTree<Termi.SurfaceView>.FocusDirection = splitDirection.toSplitTreeFocusDirection()
                guard controller.surfaceTree.focusTarget(for: focusDirection, from: targetNode) != nil else {
                    return false
                }

                // We have a valid target, post the notification to perform the navigation
                NotificationCenter.default.post(Termi.Message.FocusSplit(surface: surfaceView, direction: splitDirection), subject: surfaceView)

                return true

            default:
                assertionFailure()
                return false
            }
    }

    private static func gotoWindow(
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

    private static func resizeSplit(
        _ app: termi_app_t,
        target: termi_target_s,
        resize: termi_action_resize_split_s) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("resize split does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                guard let controller = surfaceView.window?.windowController as? BaseTerminalController else { return false }

                // If the window has no splits, the action is not performable
                guard controller.surfaceTree.isSplit else { return false }

                guard let resizeDirection = Termi.SplitResizeDirection.from(direction: resize.direction) else { return false }
                NotificationCenter.default.post(Termi.Message.ResizeSplit(surface: surfaceView, direction: resizeDirection, amount: resize.amount), subject: surfaceView)
                return true

            default:
                assertionFailure()
                return false
            }
    }

    private static func equalizeSplits(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("equalize splits does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.EqualizeSplits(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func toggleSplitZoom(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle split zoom does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            guard let controller = surfaceView.window?.windowController as? BaseTerminalController else { return false }

            // If the window has no splits, the action is not performable
            guard controller.surfaceTree.isSplit else { return false }

            NotificationCenter.default.post(Termi.Message.ToggleSplitZoom(surface: surfaceView), subject: surfaceView)
            return true

        default:
            assertionFailure()
            return false
        }
    }

    private static func controlInspector(
        _ app: termi_app_t,
        target: termi_target_s,
        mode: termi_action_inspector_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle inspector does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.ControlInspector(surface: surfaceView, mode: mode), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func exportTerminalIO(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_export_terminal_io_s
    ) -> Bool {
        guard target.tag == TERMI_TARGET_SURFACE,
              let surface = target.target.surface,
              let surfaceView = self.surfaceView(from: surface),
              let window = surfaceView.window,
              let contents = v.contents
        else { return false }

        // The action data is borrowed for the duration of this callback,
        // so copy it before presenting the asynchronous save panel.
        let data = Data(bytes: contents, count: v.len)
        Task { @MainActor in
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.plainText]
            panel.canCreateDirectories = true
            panel.nameFieldStringValue = "termi-terminal-io.txt"
            guard await panel.beginSheetModal(for: window) == .OK,
                  let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                Termi.logger.error(
                    "Failed to export terminal IO events: \(error, privacy: .public)"
                )
            }
        }

        return true
    }

    private static func showDesktopNotification(
        _ app: termi_app_t,
        target: termi_target_s,
        n: termi_action_desktop_notification_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("desktop notification does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let title = String(cString: n.title!, encoding: .utf8) else { return }
            guard let body = String(cString: n.body!, encoding: .utf8) else { return }
            showDesktopNotification(surfaceView, title: title, body: body)

        default:
            assertionFailure()
        }
    }

    private static func showDesktopNotification(
        _ surfaceView: Termi.SurfaceView,
        title: String,
        body: String,
        requireFocus: Bool = true) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { _, error in
            if let error = error {
                Termi.logger.error("Error while requesting notification authorization: \(error, privacy: .public)")
            }
        }

        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else {
                if settings.authorizationStatus == .denied {
                    Task { @MainActor in NotificationPermissionAlert.showOnce() }
                }
                return
            }
            // The settings callback runs off the main thread.
            Task { @MainActor in
                surfaceView.showUserNotification(
                    title: title,
                    body: body,
                    requireFocus: requireFocus
                )
            }
        }
    }

    private static func commandStarted(_ app: termi_app_t, target: termi_target_s) {
        guard target.tag == TERMI_TARGET_SURFACE,
              let surface = target.target.surface,
              let surfaceView = self.surfaceView(from: surface) else { return }
        surfaceView.commandStatus.start()
    }

    private static func commandFinished(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_command_finished_s
    ) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("command finished does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            // Tabs and the attach bar show the last command's result.
            surfaceView.commandStatus.finish(
                exitCode: v.exit_code < 0 ? nil : Int(v.exit_code),
                duration: .nanoseconds(v.duration))

            // Determine if we even care about command finish notifications
            guard let config = (NSApplication.shared.delegate as? AppDelegate)?.termi.config else { return }
            switch config.notifyOnCommandFinish {
            case .never:
                return

            case .unfocused:
                if surfaceView.focused { return }

            case .always:
                break
            }

            // Determine if the command was slow enough
            let duration = Duration.nanoseconds(v.duration)
            guard Duration.nanoseconds(v.duration) >= config.notifyOnCommandFinishAfter else { return }

            let actions = config.notifyOnCommandFinishAction

            if actions.contains(.bell) {
                NotificationCenter.default.post(Termi.Message.BellDidRing(surface: surfaceView), subject: surfaceView)
            }

            if actions.contains(.notify) {
                let title: String
                if v.exit_code < 0 {
                    title = "Command Finished"
                } else if v.exit_code == 0 {
                    title = "Command Succeeded"
                } else {
                    title = "Command Failed"
                }

                let body: String
                let formattedDuration = duration.formatted(
                    .units(
                        allowed: [.hours, .minutes, .seconds, .milliseconds],
                        width: .abbreviated,
                        fractionalPart: .hide
                    )
                )
                if v.exit_code < 0 {
                    body = "Command took \(formattedDuration)."
                } else {
                    body = "Command took \(formattedDuration) and exited with code \(v.exit_code)."
                }

                showDesktopNotification(
                    surfaceView,
                    title: title,
                    body: body,
                    requireFocus: false
                )
            }

        default:
            assertionFailure()
        }
    }

    private static func toggleFloatWindow(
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

    private static func toggleBackgroundOpacity(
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

    private static func toggleSecureInput(
        _ app: termi_app_t,
        target: termi_target_s,
        mode mode_raw: termi_action_secure_input_e
    ) {
        guard let mode = Termi.SetSecureInput.from(mode_raw) else { return }

        switch target.tag {
        case TERMI_TARGET_APP:
            guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
            appDelegate.setSecureInput(mode)

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let appState = self.appState(fromView: surfaceView) else { return }
            guard appState.config.autoSecureInput else { return }

            switch mode {
            case .on:
                surfaceView.passwordInput = true

            case .off:
                surfaceView.passwordInput = false

            case .toggle:
                surfaceView.passwordInput = !surfaceView.passwordInput
            }

        default:
            assertionFailure()
        }
    }

    private static func toggleQuickTerminal(
        _ app: termi_app_t,
        target: termi_target_s
    ) {
        guard let appDelegate = NSApplication.shared.delegate as? AppDelegate else { return }
        appDelegate.toggleQuickTerminal(self)
    }

    private static func setTitle(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_set_title_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set title does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let title = String(cString: v.title!, encoding: .utf8) else { return }
            surfaceView.setTitle(title)

        default:
            assertionFailure()
        }
    }

    private static func setTabTitle(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_set_title_s
    ) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set tab title does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let title = String(cString: v.title!, encoding: .utf8) else { return false }
            let titleOverride = title.isEmpty ? nil : title
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            guard let window = surfaceView.window,
                  let controller = window.windowController as? BaseTerminalController
            else { return false }
            controller.titleOverride = titleOverride
            return true

        default:
            assertionFailure()
            return false
        }
    }

    private static func showChildExited(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_surface_message_childexited_s,
    ) -> Bool {
        switch target.tag {
        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            // We handle this when the window is visible and timetime_ms is greater than 0,
            // which will rule out exit codes on launch
            guard surfaceView.window != nil, v.timetime_ms > 0 else { return false }
            guard let config = (NSApplication.shared.delegate as? AppDelegate)?.termi.config else { return false }
            surfaceView.setChildExitedMessage(.init(v, threshold: config.abnormalCommandExitRuntime))
            return true
        default:
            return false
        }
    }

    private static func copyTitleToClipboard(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            let title = surfaceView.title
            if title.isEmpty { return false }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(title, forType: .string)
            return true

        default:
            return false
        }
    }

    private static func promptTitle(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_prompt_title_e) -> Bool {
        let promptTitle = Termi.Action.PromptTitle(v)
        switch promptTitle {
        case .surface:
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("set title prompt does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                surfaceView.promptTitle()
                return true

            default:
                assertionFailure()
                return false
            }

        case .tab:
            switch target.tag {
            case TERMI_TARGET_APP:
                guard let window = NSApp.mainWindow ?? NSApp.keyWindow,
                      let controller = window.windowController as? BaseTerminalController
                else { return false }
                controller.promptTabTitle()
                return true

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                guard let window = surfaceView.window,
                      let controller = window.windowController as? BaseTerminalController
                else { return false }
                controller.promptTabTitle()
                return true

            default:
                assertionFailure()
                return false
            }
        }
    }

    private static func pwdChanged(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_pwd_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("pwd change does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let pwd = String(cString: v.pwd!, encoding: .utf8) else { return }
            surfaceView.pwd = pwd

        default:
            assertionFailure()
        }
    }

    private static func setMouseShape(
        _ app: termi_app_t,
        target: termi_target_s,
        shape: termi_action_mouse_shape_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set mouse shapes nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            surfaceView.setCursorShape(shape)

        default:
            assertionFailure()
        }
    }

    private static func setMouseVisibility(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_mouse_visibility_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set mouse shapes nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            switch v {
            case TERMI_MOUSE_VISIBLE:
                surfaceView.setCursorVisibility(true)

            case TERMI_MOUSE_HIDDEN:
                surfaceView.setCursorVisibility(false)

            default:
                return
            }

        default:
            assertionFailure()
        }
    }

    private static func setMouseOverLink(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_mouse_over_link_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("mouse over link does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard v.len > 0 else {
                surfaceView.hoverUrl = nil
                return
            }

            let buffer = Data(bytes: v.url!, count: v.len)
            surfaceView.hoverUrl = String(data: buffer, encoding: .utf8)

        default:
            assertionFailure()
        }
    }

    private static func setInitialSize(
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

    private static func resetWindowSize(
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

    private static func resizeWindow(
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

    private static func setCellSize(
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

    private static func renderInspector(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("mouse over link does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            // Nothing observed the old inspectorNeedsDisplay notification; the
            // inspector view draws on its own, so there is nothing to do here.
            return

        default:
            assertionFailure()
        }
    }

    private static func rendererHealth(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_renderer_health_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("mouse over link does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.RendererHealthDidChange(surface: surfaceView, health: v), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func keySequence(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_key_sequence_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("key sequence does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            Task { @MainActor in
                if v.active {
                    NotificationCenter.default.post(Termi.Message.KeySequenceDidContinue(surface: surfaceView, key: Termi.keyboardShortcut(for: v.trigger)), subject: surfaceView)
                } else {
                    NotificationCenter.default.post(Termi.Message.KeySequenceDidEnd(surface: surfaceView), subject: surfaceView)
                }
            }

        default:
            assertionFailure()
        }
    }

    private static func keyTable(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_key_table_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("key table does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let action = Termi.Action.KeyTable(c: v) else { return }

            NotificationCenter.default.post(Termi.Message.KeyTableDidChange(surface: surfaceView, action: action), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func progressReport(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_progress_report_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("progress report does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let config = (NSApplication.shared.delegate as? AppDelegate)?.termi.config else { return }

            guard config.progressStyle else {
                Termi.logger.debug("progress_report action blocked by config")
                Task { @MainActor in
                    surfaceView.progressReport = nil
                }
                return
            }

            let progressReport = Termi.Action.ProgressReport(c: v)
            Task { @MainActor in
                if progressReport.state == .remove {
                    surfaceView.progressReport = nil
                } else {
                    surfaceView.progressReport = progressReport
                }
            }

        default:
            assertionFailure()
        }
    }

    private static func scrollbar(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_scrollbar_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("scrollbar does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let scrollbar = Termi.Action.Scrollbar(c: v)
            NotificationCenter.default.post(Termi.Message.ScrollbarDidUpdate(surface: surfaceView, scrollbar: scrollbar), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    private static func startSearch(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_start_search_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("start_search does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let startSearch = Termi.Action.StartSearch(c: v)
            Task { @MainActor in
                if let searchState = surfaceView.searchState {
                    if let needle = startSearch.needle, !needle.isEmpty {
                        searchState.setNeedle(needle)
                    }
                } else {
                    surfaceView.searchState = Termi.SurfaceView.SearchState(from: startSearch)
                }

                NotificationCenter.default.post(Termi.Message.SearchFocus(surface: surfaceView), subject: surfaceView)
            }

        default:
            assertionFailure()
        }
    }

    private static func endSearch(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("end_search does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }

            Task { @MainActor in
                surfaceView.endSearch()
            }
            return true
        default:
            assertionFailure()
            return false
        }
    }

    private static func searchTotal(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_search_total_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("search_total does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let total: UInt? = v.total >= 0 ? UInt(v.total) : nil
            Task { @MainActor in
                surfaceView.searchState?.total = total
            }

        default:
            assertionFailure()
        }
    }

    private static func searchSelected(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_search_selected_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("search_selected does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            let selected: UInt? = v.selected >= 0 ? UInt(v.selected) : nil
            Task { @MainActor in
                surfaceView.searchState?.selected = selected
            }

        default:
            assertionFailure()
        }
    }

    private static func configReload(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_reload_config_s) {
        Termi.logger.info("config reload notification")

        guard let app_ud = termi_app_userdata(app) else { return }
        let termi = Unmanaged<Termi.App>.fromOpaque(app_ud).takeUnretainedValue()

        switch target.tag {
        case TERMI_TARGET_APP:
            termi.reloadConfig(soft: v.soft)
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            termi.reloadConfig(surface: surface, soft: v.soft)

        default:
            assertionFailure()
        }
    }

    private static func configChange(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_config_change_s) {
            Termi.logger.info("config change notification")

            // Clone the config so we own the memory. It'd be nicer to not have to do
            // this but since we async send the config out below we have to own the lifetime.
            // A future improvement might be to add reference counting to config or
            // something so apprt's do not have to do this.
            let config = Termi.Config(clone: v.config)

            switch target.tag {
            case TERMI_TARGET_APP:
                // Notify the world that the app config changed
                NotificationCenter.default.post(Termi.Message.ConfigDidChange(surface: nil, config: config))

                // We also REPLACE our app-level config when this happens. This lets
                // all the various things that depend on this but are still theme specific
                // such as split border color work.
                guard let app_ud = termi_app_userdata(app) else { return }
                let termi = Unmanaged<Termi.App>.fromOpaque(app_ud).takeUnretainedValue()
                termi.config = config

                return

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return }
                guard let surfaceView = self.surfaceView(from: surface) else { return }
                NotificationCenter.default.post(Termi.Message.ConfigDidChange(surface: surfaceView, config: config), subject: surfaceView)

            default:
                assertionFailure()
            }
        }

    private static func colorChange(
        _ app: termi_app_t,
        target: termi_target_s,
        change: termi_action_color_change_s) {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("color change does nothing with an app target")
                return

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return }
                guard let surfaceView = self.surfaceView(from: surface) else { return }
                NotificationCenter.default.post(Termi.Message.ColorDidChange(surface: surfaceView, change: Termi.Action.ColorChange(c: change)), subject: surfaceView)

            default:
                assertionFailure()
            }
    }
}
