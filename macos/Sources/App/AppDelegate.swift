import AppKit
import SwiftUI
import UserNotifications
import OSLog
import Sparkle
import TermiKit

@MainActor
class AppDelegate: NSObject,
                    NSApplicationDelegate,
                    UNUserNotificationCenterDelegate,
                    TermiAppDelegate {
    // The application logger. We should probably move this at some point to a dedicated
    // class/struct but for now it lives here! 🤷‍♂️
    nonisolated static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier!,
        category: String(describing: AppDelegate.self)
    )

    /// Various menu items so that we can programmatically sync the keyboard shortcut with the Termi config
    @IBOutlet var menuAbout: NSMenuItem?
    @IBOutlet private var menuServices: NSMenu?
    @IBOutlet var menuCheckForUpdates: NSMenuItem?
    @IBOutlet var menuOpenConfig: NSMenuItem?
    @IBOutlet var menuReloadConfig: NSMenuItem?
    @IBOutlet var menuSecureInput: NSMenuItem?
    @IBOutlet var menuQuit: NSMenuItem?

    @IBOutlet var menuNewWindow: NSMenuItem?
    @IBOutlet var menuNewTab: NSMenuItem?
    @IBOutlet var menuSplitRight: NSMenuItem?
    @IBOutlet var menuSplitLeft: NSMenuItem?
    @IBOutlet var menuSplitDown: NSMenuItem?
    @IBOutlet var menuSplitUp: NSMenuItem?
    @IBOutlet var menuClose: NSMenuItem?
    @IBOutlet var menuCloseTab: NSMenuItem?
    @IBOutlet var menuCloseWindow: NSMenuItem?
    @IBOutlet var menuCloseAllWindows: NSMenuItem?

    @IBOutlet var menuUndo: NSMenuItem?
    @IBOutlet var menuRedo: NSMenuItem?
    @IBOutlet var menuCopy: NSMenuItem?
    @IBOutlet var menuPaste: NSMenuItem?
    @IBOutlet var menuPasteSelection: NSMenuItem?
    @IBOutlet var menuSelectAll: NSMenuItem?
    @IBOutlet var menuFindParent: NSMenuItem?
    @IBOutlet var menuFind: NSMenuItem?
    @IBOutlet var menuSelectionForFind: NSMenuItem?
    @IBOutlet var menuScrollToSelection: NSMenuItem?
    @IBOutlet var menuFindNext: NSMenuItem?
    @IBOutlet var menuFindPrevious: NSMenuItem?
    @IBOutlet var menuHideFindBar: NSMenuItem?

    @IBOutlet var menuToggleVisibility: NSMenuItem?
    @IBOutlet var menuToggleFullScreen: NSMenuItem?
    @IBOutlet private var menuBringAllToFront: NSMenuItem?
    @IBOutlet var menuZoomSplit: NSMenuItem?
    @IBOutlet var menuPreviousSplit: NSMenuItem?
    @IBOutlet var menuNextSplit: NSMenuItem?
    @IBOutlet var menuSelectSplitAbove: NSMenuItem?
    @IBOutlet var menuSelectSplitBelow: NSMenuItem?
    @IBOutlet var menuSelectSplitLeft: NSMenuItem?
    @IBOutlet var menuSelectSplitRight: NSMenuItem?
    @IBOutlet var menuReturnToDefaultSize: NSMenuItem?
    @IBOutlet var menuFloatOnTop: NSMenuItem?
    @IBOutlet private var menuUseAsDefault: NSMenuItem?
    @IBOutlet var menuSetAsDefaultTerminal: NSMenuItem?

    @IBOutlet var menuIncreaseFontSize: NSMenuItem?
    @IBOutlet var menuDecreaseFontSize: NSMenuItem?
    @IBOutlet var menuResetFontSize: NSMenuItem?
    @IBOutlet var menuChangeTitle: NSMenuItem?
    @IBOutlet var menuChangeTabTitle: NSMenuItem?
    @IBOutlet var menuReadonly: NSMenuItem?
    @IBOutlet var menuQuickTerminal: NSMenuItem?
    @IBOutlet var menuTerminalInspector: NSMenuItem?
    @IBOutlet var menuCommandPalette: NSMenuItem?

    @IBOutlet var menuEqualizeSplits: NSMenuItem?
    @IBOutlet var menuMoveSplitDividerUp: NSMenuItem?
    @IBOutlet var menuMoveSplitDividerDown: NSMenuItem?
    @IBOutlet var menuMoveSplitDividerLeft: NSMenuItem?
    @IBOutlet var menuMoveSplitDividerRight: NSMenuItem?

    /// The dock menu
    var dockMenu: NSMenu = NSMenu()

    /// This is only true before application has become active.
    private var applicationHasBecomeActive: Bool = false

    /// This is set in applicationDidFinishLaunching with the system uptime so we can determine the
    /// seconds since the process was launched.
    private var applicationLaunchTime: TimeInterval = 0

    /// Typed NotificationCenter observations.
    private let messageObservers = MessageObservers()

    /// AppKit treats positional command-line arguments as documents to open. This
    /// filter consumes the corresponding open-file events for arguments following
    /// `-e`. It is initialized lazily because most launches never open a file.
    private lazy var commandLineOpenFileFilter = CommandLineOpenFileFilter(
        arguments: CommandLine.arguments,
        workingDirectory: FileManager.default.currentDirectoryPath,
        fileExists: { FileManager.default.fileExists(atPath: $0) }
    )

    /// This is the current configuration from the Termi configuration that we need.
    private var derivedConfig: DerivedConfig = DerivedConfig()

    /// The termi global state. Only one per process.
    let termi: Termi.App

    /// The global undo manager for app-level state such as window restoration.
    lazy var undoManager = ExpiringUndoManager()

    /// The current state of the quick terminal.
    private var quickTerminalControllerState: QuickTerminalState = .uninitialized

    /// Whether the quick terminal has already been initialized.
    var quickControllerInitialized: Bool {
        if case .initialized = quickTerminalControllerState {
            return true
        }
        return false
    }

    /// Our quick terminal. This starts out uninitialized and only initializes if used.
    var quickController: QuickTerminalController {
        switch quickTerminalControllerState {
        case .initialized(let controller):
            return controller

        case .pendingRestore(let state):
            let controller = QuickTerminalController(
                termi,
                position: derivedConfig.quickTerminalPosition,
                baseConfig: state.baseConfig,
                restorationState: state
            )
            quickTerminalControllerState = .initialized(controller)
            return controller

        case .uninitialized:
            let controller = QuickTerminalController(
                termi,
                position: derivedConfig.quickTerminalPosition,
                restorationState: nil
            )
            quickTerminalControllerState = .initialized(controller)
            return controller
        }
    }

    /// Manages updates
    let updateController = UpdateController()
    var updateViewModel: UpdateViewModel {
        updateController.viewModel
    }

    /// The elapsed time since the process was started
    var timeSinceLaunch: TimeInterval {
        return ProcessInfo.processInfo.systemUptime - applicationLaunchTime
    }

    /// Tracks the windows that we hid for toggleVisibility.
    var hiddenState: ToggleVisibilityState?

    /// The observer for the app appearance.
    private var appearanceObserver: NSKeyValueObservation?

    /// Signals
    private var signals: [DispatchSourceSignal] = []

    private let appIconUpdater = AppIconUpdater()

    @MainActor lazy var menuShortcutManager = Termi.MenuShortcutManager()

    override init() {
#if DEBUG
        termi = Termi.App(configPath: ProcessInfo.processInfo.environment["TERMI_CONFIG_PATH"])
#else
        termi = Termi.App()
#endif
        super.init()

        termi.delegate = self
    }

    // MARK: - NSApplicationDelegate

    func applicationWillFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if
            let suite = UserDefaults.termiSuite,
            let clear = ProcessInfo.processInfo.environment["TERMI_CLEAR_USER_DEFAULTS"],
            (clear as NSString).boolValue {
            UserDefaults.termi.removePersistentDomain(forName: suite)
        }
        #endif
        UserDefaults.termi.register(defaults: [
            // Disable the automatic full screen menu item because we handle
            // it manually.
            "NSFullScreenMenuItemEverywhere": false,

            // On macOS 26 RC1, the autofill heuristic controller causes unusable levels
            // of slowdowns and CPU usage in the terminal window under certain [unknown]
            // conditions. We don't know exactly why/how. This disables the full heuristic
            // controller.
            //
            // Practically, this means things like SMS autofill don't work, but that is
            // a desirable behavior to NOT have happen for a terminal, so this is a win.
            // Manual autofill via the `Edit => AutoFill` menu item still work as expected.
            "NSAutoFillHeuristicControllerEnabled": false,
        ])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        MarkdownViewer.debugOpenAtLaunch()
        #endif

        // System settings overrides
        UserDefaults.termi.register(defaults: [
            // Disable this so that repeated key events make it through to our terminal views.
            "ApplePressAndHoldEnabled": false,
        ])

        // Store our start time
        applicationLaunchTime = ProcessInfo.processInfo.systemUptime

        // Ask for notification permission now, not on the first notification:
        // asked from inside a notification, macOS may never show the prompt and
        // the notification is dropped. macOS only prompts while undecided.
        if termi.config.desktopNotifications {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, error in
                if let error {
                    Self.logger.warning("Error requesting notification authorization: \(error, privacy: .public)")
                }
            }
        }

        // Check if secure input was enabled when we last quit.
        if UserDefaults.termi.bool(forKey: "SecureInput") != SecureInput.shared.enabled {
            toggleSecureInput(self)
        }

        // Initial config loading
        termiConfigDidChange(config: termi.config)

        // Start our update checker.
        updateController.startUpdater()
        #if DEBUG
        UpdateSimulator.debugSimulateAtLaunch(with: updateViewModel)
        TerminalTabsSimulator.simulateAtLaunch(termi)
        #endif

        // Register our service provider. This must happen after everything is initialized.
        NSApp.servicesProvider = ServiceProvider()

        // This registers the Termi => Services menu to exist.
        NSApp.servicesMenu = menuServices

        // Setup a local event monitor for app-level keyboard shortcuts. See
        // localEventHandler for more info why.
        _ = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown],
            handler: localEventHandler)

        // System notifications.
        messageObservers.observe(NSWindow.didBecomeKeyNotification) { [weak self] in
            self?.windowDidBecomeKey($0)
        }
        messageObservers.observe(NSTextInputContext.keyboardSelectionDidChangeNotification) { [weak self] _ in
            self?.keyboardSelectionDidChange()
        }

        // Typed app messages.
        messageObservers.observe(Termi.Message.QuickTerminalVisibilityDidChange.self) { [weak self] in
            self?.quickTerminalDidChangeVisibility($0)
        }
        messageObservers.observe(Termi.Message.ConfigDidChange.self) { [weak self] in
            self?.termiConfigDidChange($0)
        }
        messageObservers.observe(Termi.Message.BellDidRing.self) { [weak self] _ in
            self?.termiBellDidRing()
        }
        messageObservers.observe(Termi.Message.WindowBellDidChange.self) { [weak self] _ in
            self?.syncDockBadge()
        }
        messageObservers.observe(Termi.Message.NewWindow.self) { [weak self] in
            self?.termiNewWindow($0)
        }
        messageObservers.observe(Termi.Message.NewTab.self) { [weak self] in
            self?.termiNewTab($0)
        }

        // Configure user notifications
        let actions = [
            UNNotificationAction(identifier: Termi.userNotificationActionShow, title: "Show")
        ]

        let center = UNUserNotificationCenter.current()

        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: Termi.userNotificationCategory,
                actions: actions,
                intentIdentifiers: [],
                options: [.customDismissAction]
            )
        ])
        center.delegate = self

        // Observe our appearance so we can report the correct value to libtermi.
        self.appearanceObserver = NSApplication.shared.observe(
            \.effectiveAppearance,
             options: [.new, .initial]
        ) { _, change in
            guard let isDark = change.newValue?.isDark else { return }
            // NSApp's appearance changes (and .initial fires) on the main thread.
            MainActor.assumeIsolated {
                guard let app = self.termi.app else { return }
                let scheme: termi_color_scheme_e
                if isDark {
                    scheme = TERMI_COLOR_SCHEME_DARK
                } else {
                    scheme = TERMI_COLOR_SCHEME_LIGHT
                }

                termi_app_set_color_scheme(app, scheme)
            }
        }

        // Setup our menu
        setupMenuImages()

        // Setup signal handlers
        setupSignals()

        switch Termi.launchSource {
        case .app:
            // Don't have to do anything.
            break

        case .zig_run, .cli:
            // Part of launch services (clicking an app, using `open`, etc.) activates
            // the application and brings it to the front. When using the CLI we don't
            // get this behavior, so we have to do it manually.

            // This never gets called until we click the dock icon. This forces it
            // activate immediately.
            applicationDidBecomeActive(.init(name: NSApplication.didBecomeActiveNotification))

            // We run in the background, this forces us to the front.
            Task { @MainActor in
                NSApp.setActivationPolicy(.regular)
                NSApp.activate(ignoringOtherApps: true)
                NSApp.unhide(nil)
                NSApp.arrangeInFront(nil)
            }
        }
    }

    func applicationDidHide(_ notification: Notification) {
        // Keep track of our hidden state to restore properly
        self.hiddenState = .init()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        // If we're back manually then clear the hidden state because macOS handles it.
        self.hiddenState = nil

        // First launch stuff
        if !applicationHasBecomeActive {
            applicationHasBecomeActive = true

            // Let's launch our first window. We only do this if we have no other windows. It
            // is possible to have other windows in a few scenarios:
            //   - if we're opening a URL since `application(_:openFile:)` is called before this.
            //   - if we're restoring from persisted state
            if TerminalController.all.isEmpty && derivedConfig.initialWindow {
                undoManager.disableUndoRegistration()
                _ = TerminalController.newWindow(termi)
                undoManager.enableUndoRegistration()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return derivedConfig.shouldQuitAfterLastWindowClosed
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let windows = NSApplication.shared.windows
        if windows.isEmpty { return .terminateNow }

        // If we've already accepted to install an update, then we don't need to
        // confirm quit. The user is already expecting the update to happen.
        if updateController.shouldTerminateWithoutWarning {
            return .terminateNow
        }

        // If the user is shutting down, restarting, or logging out, we don't confirm quit.
        why: if let event = NSAppleEventManager.shared().currentAppleEvent {
            // If all Termi windows are in the background (i.e. you Cmd-Q from the Cmd-Tab
            // view), then this is null. I don't know why (pun intended) but we have to
            // guard against it.
            guard let keyword = AEKeyword("why?") else { break why }

            if let why = event.attributeDescriptor(forKeyword: keyword) {
                switch why.typeCodeValue {
                case kAEShutDown, kAERestart, kAEReallyLogOut:
                    return .terminateNow

                default:
                    break
                }
            }
        }

        // If our app says we don't need to confirm, we can exit now.
        if !termi.needsConfirmQuit { return .terminateNow }

        return terminate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        // We have no notifications we want to persist after death,
        // so remove them all now. In the future we may want to be
        // more selective and only remove surface-targeted notifications.
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    /// This is called when the application is already open and someone double-clicks the icon
    /// or clicks the dock icon.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // If we have visible windows then we allow macOS to do its default behavior
        // of focusing one of them.
        guard !flag else { return true }

        // If we have any windows in our terminal manager we don't do anything.
        // This is possible with flag set to false if there a race where the
        // window is still initializing and is not visible but the user clicked
        // the dock icon.
        guard TerminalController.all.isEmpty else { return true }

        // If the application isn't active yet then we don't want to process
        // this because we're not ready. This happens sometimes in Xcode runs
        // but I haven't seen it happen in releases. I'm unsure why.
        guard applicationHasBecomeActive else { return true }

        if #available(macOS 27.0, *) {
            // It seems that with macOS 27, running an App Intent against an already
            // running app (from Shortcuts, Spotlight, the `shortcuts` CLI, ...)
            // opens the app through LaunchServices in the background before the
            // intent is delivered, which we receive as a reopen event.
            //
            // Ignore reopens from the intents runner unless it asked for us to come to
            // the front to prevent creating two windows (#14107).
            let appIntentsRunnerBundleIdentifiers: Set<String> = [
                "com.apple.WorkflowKit.BackgroundShortcutRunner",
                "com.apple.shortcuts",
                "com.apple.siriactionsd",
            ]

            if let event = NSAppleEventManager.shared().currentAppleEvent,
               let sender = event.senderBundleIdentifier,
               appIntentsRunnerBundleIdentifiers.contains(sender),
               !event.expectsActivation {
                AppDelegate.logger.info("reopen triggered by shortcuts (\(sender)), ignoring...")
                return true
            }
        }

        // No visible windows, open a new one.
        _ = TerminalController.newWindow(termi)
        return false
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        // `-e` makes existing path arguments part of the child command, but
        // AppKit also reports those paths as documents to open. Only consume
        // matching command arguments so unrelated Finder or Dock requests work.
        if commandLineOpenFileFilter.shouldIgnore(filename) {
            Self.logger.debug("ignoring command argument open-file event path=\(filename, privacy: .public)")
            return true
        }

        // Termi will validate as well but we can avoid creating an entirely new
        // surface by doing our own validation here. We can also show a useful error
        // this way.

        var isDirectory = ObjCBool(true)
        guard FileManager.default.fileExists(atPath: filename, isDirectory: &isDirectory) else { return false }

        // Set to true if confirmation is required before starting up the
        // new terminal.
        var requiresConfirm: Bool = false

        // Initialize the surface config which will be used to create the tab or window for the opened file.
        var config = Termi.SurfaceConfiguration()

        // Markdown files are shown in the viewer, never executed.
        let fileURL = URL(filePath: filename)
        let markdownURL = MarkdownViewer.canOpen(fileURL) ? fileURL : nil

        if markdownURL != nil {
            config.workingDirectory = (filename as NSString).deletingLastPathComponent
        } else if isDirectory.boolValue {
            // When opening a directory, check the configuration to decide
            // whether to open in a new tab or new window.
            config.workingDirectory = filename
        } else {
            // Unconditionally require confirmation in the file execution case.
            // In the future I have ideas about making this more fine-grained if
            // we can not inherit of unsandboxed state. For now, we need to confirm
            // because there is a sandbox escape possible if a sandboxed application
            // somehow is tricked into `open`-ing a non-sandboxed application.
            requiresConfirm = true

            // Refuse to execute a file whose path contains control characters.
            //
            // We run the file by typing its quoted path into the shell (see
            // `initialInput` below). Quoting can't protect against control
            // characters, because they act as keys while being typed. For
            // example, a file named "Foo<Ctrl-U>ls<Return>" erases the quoted
            // path and runs `ls` instead. These characters are also invisible
            // in the confirmation dialog, so the user would be approving a
            // command they can't see. No legitimate file needs them, so we
            // reject the file outright. See
            // `Termi.Shell.containsControlCharacters` for more detail.
            guard !Termi.Shell.containsControlCharacters(filename) else {
                // `debugDescription` makes the hidden characters visible in the log.
                Self.logger.warning("refusing to execute file with control characters path=\(filename.debugDescription, privacy: .public)")
                let alert = NSAlert()
                alert.messageText = "Cannot Execute File"
                alert.informativeText = "This file's path contains hidden control characters, which could make Termi run a different command than the one shown."
                alert.addButton(withTitle: "OK")
                alert.alertStyle = .warning
                alert.runModal()
                return false
            }

            // When opening a file, we want to execute the file. To do this, we
            // don't override the command directly, because it won't load the
            // profile/rc files for the shell, which is super important on macOS
            // due to things like Homebrew. Instead, we set the command to
            // `<filename>; exit` which is what Terminal and iTerm2 do.
            config.initialInput = "\(Termi.Shell.quote(filename)); exit\n"

            // For commands executed directly, we want to ensure we wait after exit
            // because in most cases scripts don't block on exit and we don't want
            // the window to just flash closed once complete.
            config.waitAfterCommand = true

            // Set the parent directory to our working directory so that relative
            // paths in scripts work.
            config.workingDirectory = (filename as NSString).deletingLastPathComponent
        }

        if requiresConfirm {
            // Confirmation required. We use an app-wide NSAlert for now. In the future we
            // may want to show this as a sheet on the focused window (especially if we're
            // opening a tab). I'm not sure.
            let alert = NSAlert()
            alert.messageText = "Allow Termi to execute \"\(filename)\"?"
            alert.addButton(withTitle: "Allow")
            alert.addButton(withTitle: "Cancel")
            alert.alertStyle = .warning
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                break

            default:
                return false
            }
        }

        let controller: TerminalController? = switch termi.config.macosDockDropBehavior {
        case .new_tab:
            TerminalController.newTab(
                termi,
                from: TerminalController.preferredParent?.window,
                withBaseConfig: config
            )
        case .new_window: TerminalController.newWindow(termi, withBaseConfig: config)
        }

        if let markdownURL {
            controller?.surfaceTree.root?.leftmostLeaf().showMarkdown(markdownURL)
        }

        return true
    }

    /// Setup signal handlers
    private func setupSignals() {
        // Register a signal handler for config reloading. It appears that all
        // of this is required. I've commented each line because its a bit unclear.
        // Warning: signal handlers don't work when run via Xcode. They have to be
        // run on a real app bundle.

        // We need to ignore signals we register with makeSignalSource or they
        // don't seem to handle.
        signal(SIGUSR2, SIG_IGN)

        // Make the signal source and register our event handle. We keep a weak
        // ref to ourself so we don't create a retain cycle.
        let sigusr2 = DispatchSource.makeSignalSource(signal: SIGUSR2, queue: .main)
        sigusr2.setEventHandler { [weak self] in
            guard let self else { return }
            Termi.logger.info("reloading configuration in response to SIGUSR2")
            self.termi.reloadConfig()
        }

        // The signal source starts unactivated, so we have to resume it once
        // we setup the event handler.
        sigusr2.resume()

        // We need to keep a strong reference to it so it isn't disabled.
        signals.append(sigusr2)
    }

    // MARK: Notifications and Events

    /// This handles events from the NSEvent.addLocalEventMonitor. We use this so we can get
    /// events without any terminal windows open.
    private func localEventHandler(_ event: NSEvent) -> NSEvent? {
        return switch event.type {
        case .keyDown:
            localEventKeyDown(event)

        default:
            event
        }
    }

    private func localEventKeyDown(_ event: NSEvent) -> NSEvent? {
        // If the tab overview is visible and escape is pressed, close it.
        // This can't POSSIBLY be right and is probably a FirstResponder problem
        // that we should handle elsewhere in our program. But this works and it
        // is guarded by the tab overview currently showing.
        if event.keyCode == 0x35, // Escape key
           let window = NSApp.keyWindow,
           let tabGroup = window.tabGroup,
           tabGroup.isOverviewVisible {
            window.toggleTabOverview(nil)
            return nil
        }

        // If we have a main window then we don't process any of the keys
        // because we let it capture and propagate.
        guard NSApp.mainWindow == nil else { return event }

        // If this event as-is would result in a key binding then we send it.
        if let app = termi.app, let config = termi.config.config {
            var termiEvent = event.termiKeyEvent(TERMI_ACTION_PRESS)
            let match = (event.characters ?? "").withCString { ptr in
                termiEvent.text = ptr
                if !termi_config_key_is_binding(config, termiEvent) {
                    return false
                }

                return termi_app_key(app, termiEvent)
            }

            // If the key was handled by Termi we stop the event chain. If
            // the key wasn't handled then we let it fall through and continue
            // processing. This is important because some bindings may have no
            // affect at this scope.
            if match {
                return nil
            }
        }

        // If this event would be handled by our menu then we do nothing.
        if let mainMenu = NSApp.mainMenu,
           mainMenu.performKeyEquivalent(with: event) {
            return nil
        }

        // If we reach this point then we try to process the key event
        // through the Termi key mechanism.

        // Termi must be loaded
        guard let termi = self.termi.app else { return event }

        // Build our event input and call termi
        if termi_app_key(termi, event.termiKeyEvent(TERMI_ACTION_PRESS)) {
            // The key was used so we want to stop it from going to our Mac app
            Termi.logger.debug("local key event handled event=\(event, privacy: .public)")
            return nil
        }

        return event
    }

    private func windowDidBecomeKey(_ notification: Notification) {
        syncFloatOnTopMenu(notification.object as? NSWindow)
    }

    private func quickTerminalDidChangeVisibility(_ message: Termi.Message.QuickTerminalVisibilityDidChange) {
        let quickController = message.controller
        self.menuQuickTerminal?.state = if quickController.visible { .on } else { .off }
    }

    private func termiConfigDidChange(_ message: Termi.Message.ConfigDidChange) {
        // We only care if the configuration is a global configuration, not a surface one.
        guard message.surface == nil else { return }

        termiConfigDidChange(config: message.config)
    }

    private func keyboardSelectionDidChange() {
        syncMenuShortcuts(termi.config)
        TerminalController.all.forEach { $0.relabelTabs() }
    }

    private func termiBellDidRing() {
        if termi.config.bellFeatures.contains(.system) {
            NSSound.beep()
        }

        if termi.config.bellFeatures.contains(.audio) {
            if let configPath = termi.config.bellAudioPath,
               let sound = NSSound(contentsOfFile: configPath.path, byReference: false) {
                sound.volume = termi.config.bellAudioVolume
                sound.play()
            }
        }

        if termi.config.bellFeatures.contains(.attention) {
            // Bounce the dock icon if we're not focused.
            NSApp.requestUserAttention(.informationalRequest)
        }
    }

    // Called from notification-settings callbacks, which run off the main thread.
    nonisolated private func requestBadgeAuthorizationAndSet() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.badge]) { granted, error in
            if let error = error {
                Self.logger.warning("Error requesting badge authorization: \(error, privacy: .public)")
                return
            }

            // Permission granted, set the badge
            if granted {
                Task { @MainActor in
                    self.setDockBadge()
                }
            }
        }
    }

    private func syncDockBadge() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized:
                // If we're authorized and allow badges, then set the badge.
                if settings.badgeSetting == .enabled {
                    Task { @MainActor in
                        self.setDockBadge()
                    }
                } else if settings.badgeSetting == .notSupported {
                    // If badge setting is not supported, we may be in a sandbox that doesn't allow it.
                    // We can still attempt to set the badge and hope for the best, but we should also
                    // request authorization just in case it is a permissions issue.
                    self.requestBadgeAuthorizationAndSet()
                }

            case .notDetermined:
                // Not determined yet, request authorization for badge
                self.requestBadgeAuthorizationAndSet()

            case .denied, .provisional, .ephemeral:
                // In these known non-authorized states, do not attempt to set the badge.
                break

            @unknown default:
                // Handle future unknown states by doing nothing.
                break
            }
        }
    }

    private func termiNewWindow(_ message: Termi.Message.NewWindow) {
        _ = TerminalController.newWindow(termi, withBaseConfig: message.config)
    }

    private func termiNewTab(_ message: Termi.Message.NewTab) {
        guard let surfaceView = message.surface else { return }
        guard let window = surfaceView.window else { return }

        // We only want to listen to new tabs if the focused parent is
        // a regular terminal controller.
        guard window.windowController is TerminalController else { return }

        _ = TerminalController.newTab(termi, from: window, withBaseConfig: message.config)
    }

    private func setDockBadge() {
        let bellCount = NSApp.windows
            .compactMap { $0.windowController as? BaseTerminalController }
            .reduce(0) { $0 + ($1.bell ? 1 : 0) }
        let wantsBadge = termi.config.bellFeatures.contains(.attention) && bellCount > 0
        let label = wantsBadge ? (bellCount > 99 ? "99+" : String(bellCount)) : nil
        NSApp.dockTile.badgeLabel = label
        NSApp.dockTile.display()
    }

    private func termiConfigDidChange(config: Termi.Config) {
        // Update the config we need to store
        self.derivedConfig = DerivedConfig(config)

        // Depending on the "window-save-state" setting we have to set the NSQuitAlwaysKeepsWindows
        // configuration. This is the only way to carefully control whether macOS invokes the
        // state restoration system.
        switch config.windowSaveState {
        case "never": UserDefaults.termi.setValue(false, forKey: "NSQuitAlwaysKeepsWindows")
        case "always": UserDefaults.termi.setValue(true, forKey: "NSQuitAlwaysKeepsWindows")
        case "default": fallthrough
        default: UserDefaults.termi.removeObject(forKey: "NSQuitAlwaysKeepsWindows")
        }

        // Sync our auto-update settings. If SUEnableAutomaticChecks (in our Info.plist) is
        // explicitly false (NO), auto-updates are disabled. Otherwise, we use the behavior
        // defined by our "auto-update" configuration (if set) or fall back to Sparkle
        // user-based defaults.
        if Bundle.main.infoDictionary?["SUEnableAutomaticChecks"] as? Bool == false {
            updateController.updater.automaticallyChecksForUpdates = false
            updateController.updater.automaticallyDownloadsUpdates = false
        } else if let autoUpdate = config.autoUpdate {
            updateController.updater.automaticallyChecksForUpdates =
                autoUpdate == .check || autoUpdate == .download
            updateController.updater.automaticallyDownloadsUpdates =
                autoUpdate == .download
            /*
             To test `auto-update` easily, uncomment the line below and
             delete `SUEnableAutomaticChecks` in Termi-Info.plist.

             Note: When `auto-update = download`, you may need to
             `Clean Build Folder` if a background install has already begun.
             */
            // updateController.updater.checkForUpdatesInBackground()
        }

        // Config could change keybindings, so update everything that depends on that
        Task { @MainActor in
            self.syncMenuShortcuts(config)
        }
        TerminalController.all.forEach { $0.relabelTabs() }

        // Update our badge since config can change what we show.
        syncDockBadge()

        // Config could change window appearance. We wrap this in an async queue because when
        // this is called as part of application launch it can deadlock with an internal
        // AppKit mutex on the appearance.
        Task { @MainActor in self.syncAppearance(config: config) }

        // Decide whether to hide/unhide app from dock and app switcher
        switch config.macosHidden {
        case .never:
            NSApp.setActivationPolicy(.regular)

        case .always:
            NSApp.setActivationPolicy(.accessory)
        }

        // If we have configuration errors, we need to show them.
        let c = ConfigurationErrorsController.sharedInstance
        c.errors = config.errors
        if c.errors.count > 0 {
            if c.window == nil || !c.window!.isVisible {
                c.showWindow(self)
            }
        }

        // We need to handle our global event tap depending on if there are global
        // events that we care about in Termi.
        if termi_app_has_global_keybinds(termi.app!) {
            if timeSinceLaunch > 5 {
                // If the process has been running for awhile we enable right away
                // because no windows are likely to pop up.
                GlobalEventTap.shared.enable()
            } else {
                // If the process just started, we wait a couple seconds to allow
                // the initial windows and so on to load so our permissions dialog
                // doesn't get buried.
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    GlobalEventTap.shared.enable()
                }
            }
        } else {
            GlobalEventTap.shared.disable()
        }

        updateAppIcon(from: config)
    }

    /// Sync the appearance of our app with the theme specified in the config.
    private func syncAppearance(config: Termi.Config) {
        NSApplication.shared.appearance = .init(termiConfig: config)
    }

    private func updateAppIcon(from config: Termi.Config) {
        // Read the icon (and any custom icon file) here: Config is not Sendable.
        let icon = AppIcon(config: config)
        let updater = appIconUpdater
        Task.detached {
            await updater.update(icon: icon)
        }
    }

    // MARK: - Restorable State

    /// We support NSSecureCoding for restorable state. Required as of macOS Sonoma (14) but a good idea anyways.
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

    func application(_ app: NSApplication, willEncodeRestorableState coder: NSCoder) {
        guard termi.config.windowSaveState != "never" else { return }

        // Encode our quick terminal state if we have it.
        switch quickTerminalControllerState {
        case .initialized(let controller) where controller.restorable:
            let data = QuickTerminalRestorableState(from: controller)
            data.encode(with: coder)

        case .pendingRestore(let state):
            state.encode(with: coder)

        default:
            break
        }
    }

    func application(_ app: NSApplication, didDecodeRestorableState coder: NSCoder) {
        Self.logger.debug("application will restore window state")

        // Decode our quick terminal state.
        if termi.config.windowSaveState != "never",
            let state = QuickTerminalRestorableState(coder: coder) {
            quickTerminalControllerState = .pendingRestore(state)
        }
    }

    // MARK: - UNUserNotificationCenterDelegate

    // UserNotifications calls its delegate on a private queue, so read what we need there
    // and hop to the main actor with only Sendable values.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = Termi.App.UserNotificationInfo(response.notification)
        let actionIdentifier = response.actionIdentifier
        await termi.handleUserNotification(info, actionIdentifier: actionIdentifier)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        let info = Termi.App.UserNotificationInfo(notification)
        let shouldPresent = await termi.shouldPresentNotification(info)
        return shouldPresent ? [.banner, .sound] : []
    }

    // MARK: - TermiAppDelegate

    func findSurface(forUUID uuid: UUID) -> Termi.SurfaceView? {
        for c in TerminalController.all {
            for view in c.surfaceTree where view.id == uuid {
                return view
            }
        }

        return nil
    }

    // MARK: - Global State

    func setSecureInput(_ mode: Termi.SetSecureInput) {
        let input = SecureInput.shared
        switch mode {
        case .on:
            input.global = true

        case .off:
            input.global = false

        case .toggle:
            input.global.toggle()
        }
        self.menuSecureInput?.state = if input.global { .on } else { .off }
        UserDefaults.termi.set(input.global, forKey: "SecureInput")
    }
}

/// Represents the state of the quick terminal controller.
private enum QuickTerminalState {
    /// Controller has not been initialized and has no pending restoration state.
    case uninitialized
    /// Restoration state is pending; controller will use this when first accessed.
    case pendingRestore(QuickTerminalRestorableState)
    /// Controller has been initialized.
    case initialized(QuickTerminalController)
}
