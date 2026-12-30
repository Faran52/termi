import AppKit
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

        case TERMI_ACTION_COMMAND_HEADER:
            commandHeader(app, target: target, v: action.action.command_header)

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
