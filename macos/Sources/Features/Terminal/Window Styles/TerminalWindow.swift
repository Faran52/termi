import AppKit
import SwiftUI
import TermiKit

/// The base class for all standalone, "normal" terminal windows. This sets the basic
/// style and configuration of the window based on the app configuration.
class TerminalWindow: NSWindow {
    /// Typed NotificationCenter observations; subclasses add theirs here too.
    let messageObservers = MessageObservers()

    /// Frame observations of the titlebar text fields, replaced on each title appearance sync.
    private let titlebarFieldObservers = MessageObservers()

    /// Posted by AppKit before any menu opens; no public constant exists for it.
    private static let menuWillOpenNotification = Notification.Name(rawValue: "NSMenuWillOpenNotification") // swiftlint:disable:this no_notification_name

    /// This is the key in UserDefaults to use for the default `level` value. This is
    /// used by the manual float on top menu item feature.
    static let defaultLevelKey: String = "TerminalDefaultLevel"

    /// The view model for SwiftUI views
    private var viewModel = ViewModel()

    /// Reset split zoom button in titlebar
    private let resetZoomAccessory = NSTitlebarAccessoryViewController()

    /// Update notification UI in titlebar
    private let updateAccessory = NSTitlebarAccessoryViewController()

    /// The round + at the right of the title bar while there is no tab bar.
    private lazy var newTabAccessory = NewTabTitlebarAccessory { [weak self] in
        self?.terminalController?.newTab(self)
    }

    /// The activity mark at the tab's right end (spinner, bell dot, failed ✗).
    private lazy var tabActivityMarkView: NSHostingView<TabActivityMarkView> = {
        let view = NSHostingView(rootView: TabActivityMarkView(mark: tabActivity.mark))
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    /// Refreshes the tab tooltip's running time while a command runs.
    private var tabToolTipTask: Task<Void, Never>?

    /// The configuration derived from the Termi config so we don't need to rely on references.
    private(set) var derivedConfig: DerivedConfig = .init()

    /// Handles inline tab title editing for this host window.
    private(set) lazy var tabTitleEditor = TabTitleEditor(
        hostWindow: self,
        delegate: self
    )

    /// Whether this window supports the update accessory. If this is false, then views within this
    /// window should determine how to show update notifications.
    var supportsUpdateAccessory: Bool {
        // Native window supports it.
        true
    }

    /// Whether this window shows the one-tab + button in its title bar.
    var supportsNewTabAccessory: Bool { true }

    /// Glass effect view for liquid glass background when transparency is enabled
    private var glassEffectView: NSView?

    /// Gets the terminal controller from the window controller.
    var terminalController: TerminalController? {
        windowController as? TerminalController
    }

    /// The color assigned to this window's tab. Setting this updates the tab color indicator
    /// and marks the window's restorable state as dirty.
    var tabColor: TerminalTabColor = .none {
        didSet {
            guard tabColor != oldValue else { return }
            tab.attributedTitle = attributedTitle
            invalidateRestorableState()
        }
    }

    /// The focused pane's command and bell state, shown as the tab's mark and tooltip.
    var tabActivity = TabActivity() {
        didSet {
            guard tabActivity != oldValue else { return }
            if tabActivity.mark != oldValue.mark {
                tabActivityMarkView.rootView = TabActivityMarkView(mark: tabActivity.mark)
            }
            syncTabToolTip()
        }
    }

    private func syncTabToolTip() {
        tab.toolTip = tabActivity.toolTip()

        // The running time in the tooltip ticks while a command runs.
        guard tabActivity.mark == .running else {
            tabToolTipTask?.cancel()
            tabToolTipTask = nil
            return
        }
        guard tabToolTipTask == nil else { return }
        tabToolTipTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.tab.toolTip = self.tabActivity.toolTip()
            }
        }
    }

    // MARK: NSWindow Overrides

    override var toolbar: NSToolbar? {
        didSet {
            Task { @MainActor in
                // When we have a toolbar, our SwiftUI view needs to know for layout
                self.viewModel.hasToolbar = self.toolbar != nil
            }
        }
    }

    override func awakeFromNib() {
        // Nibs load on the main thread; awakeFromNib is not annotated @MainActor in the SDK.
        MainActor.assumeIsolated {
            // This is fragile, but there doesn't seem to be an official API for customizing
            // native tab bar menus.
            messageObservers.observe(Self.menuWillOpenNotification) { [weak self] in
                self?.menuWillOpen($0)
            }

            // This is required so that window restoration properly creates our tabs
            // again. I'm not sure why this is required. If you don't do this, then
            // tabs restore as separate windows.
            tabbingMode = .preferred
            Task { @MainActor in
                self.tabbingMode = .automatic
            }

            // All new windows are based on the app config at the time of creation.
            guard let appDelegate = NSApp.delegate as? AppDelegate else { return }
            let config = appDelegate.termi.config

            // Setup our initial config
            derivedConfig = .init(config)

            // If there is a hardcoded title in the configuration, we set that
            // immediately. Future `set_title` apprt actions will override this
            // if necessary but this ensures our window loads with the proper
            // title immediately rather than on another event loop tick (see #5934)
            if let title = derivedConfig.title {
                self.title = title
            }

            // If window decorations are disabled, remove our title
            if !config.windowDecorations { styleMask.remove(.titled) }

            // NOTE: setInitialWindowPosition is NOT called here because subclass
            // awakeFromNib may add decorations (e.g. toolbar for tabs style) that
            // change the frame. It is called from TerminalController.windowDidLoad
            // after the window is fully set up.

            // If our traffic buttons should be hidden, then hide them
            if config.macosWindowButtons == .hidden {
                hideWindowButtons()
            }

            // Create our reset zoom titlebar accessory. We have to have a title
            // to do this or AppKit triggers an assertion.
            if styleMask.contains(.titled) {
                resetZoomAccessory.layoutAttribute = .right
                resetZoomAccessory.view = NSHostingView(rootView: ResetZoomAccessoryView(
                    viewModel: viewModel,
                    action: { [weak self] in
                        guard let self else { return }
                        self.terminalController?.splitZoom(self)
                    }))
                addTitlebarAccessoryViewController(resetZoomAccessory)
                resetZoomAccessory.view.translatesAutoresizingMaskIntoConstraints = false

                // Create update notification accessory. With the attach bar on, the
                // pill lives in the focused pane's attach bar instead.
                if supportsUpdateAccessory && !config.macosAttachBar {
                    updateAccessory.layoutAttribute = .right
                    updateAccessory.view = NonDraggableHostingView(rootView: UpdateAccessoryView(
                        viewModel: viewModel,
                        model: appDelegate.updateViewModel
                    ))
                    addTitlebarAccessoryViewController(updateAccessory)
                    updateAccessory.view.translatesAutoresizingMaskIntoConstraints = false
                }

                if supportsNewTabAccessory {
                    addTitlebarAccessoryViewController(newTabAccessory)
                    syncNewTabButton(checkTabGroup: false)
                }
            }

            // Setup the accessory view for tabs that shows our keyboard shortcuts,
            // zoomed state, etc. Note I tried to use SwiftUI here but ran into issues
            // where buttons were not clickable on macOS 15.
            let stackView = NSStackView()
            stackView.orientation = .horizontal
            stackView.setHuggingPriority(.defaultHigh, for: .horizontal)
            stackView.spacing = 4
            stackView.alignment = .centerY
            stackView.addArrangedSubview(tabActivityMarkView)
            stackView.addArrangedSubview(keyEquivalentLabel)
            stackView.addArrangedSubview(resetZoomTabButton)
            tab.accessoryView = stackView

            // Get our saved level
            level = UserDefaults.termi.value(forKey: Self.defaultLevelKey) as? NSWindow.Level ?? .normal
        }
    }

    // Both of these must be true for windows without decorations to be able to
    // still become key/main and receive events.
    override var canBecomeKey: Bool { return true }
    override var canBecomeMain: Bool { return true }

    override func sendEvent(_ event: NSEvent) {
        if tabTitleEditor.handleMouseDown(event) {
            return
        }

        if tabTitleEditor.handleRightMouseDown(event) {
            return
        }

        super.sendEvent(event)
    }

    override func close() {
        tabToolTipTask?.cancel()
        tabTitleEditor.finishEditing(commit: true)
        NotificationCenter.default.post(Termi.Message.TerminalWindowWillClose(window: self), subject: self)
        super.close()
    }

    override func becomeKey() {
        super.becomeKey()
        resetZoomTabButton.contentTintColor = .controlAccentColor
        tab.attributedTitle = attributedTitle
    }

    override func resignKey() {
        super.resignKey()
        resetZoomTabButton.contentTintColor = .secondaryLabelColor
        tab.attributedTitle = attributedTitle
        tabTitleEditor.finishEditing(commit: true)
    }

    override func becomeMain() {
        super.becomeMain()

        // Its possible we miss the accessory titlebar call so we check again
        // whenever the window becomes main. Both of these are idempotent.
        if tabBarView != nil {
            tabBarDidAppear()
        } else {
            tabBarDidDisappear()
        }
        syncNewTabButton()
        viewModel.isMainWindow = true
    }

    override func resignMain() {
        super.resignMain()
        viewModel.isMainWindow = false
    }

    @discardableResult
    func beginInlineTabTitleEdit(for targetWindow: NSWindow) -> Bool {
        tabTitleEditor.beginEditing(for: targetWindow)
    }

    @objc private func renameTabFromContextMenu(_ sender: NSMenuItem) {
        let targetWindow = sender.representedObject as? NSWindow ?? self
        if beginInlineTabTitleEdit(for: targetWindow) {
            return
        }

        guard let targetController = targetWindow.windowController as? BaseTerminalController else { return }
        targetController.promptTabTitle()
    }

    override func toggleTabBar(_ sender: Any?) {
        super.toggleTabBar(sender)
        // AppKit adds or removes the tab bar of the other tabs on its own schedule.
        for window in tabbedWindows ?? [self] { (window as? TerminalWindow)?.syncNewTabButton() }
        Task { @MainActor [weak self] in self?.terminalController?.relabelTabs() }
    }

    override func mergeAllWindows(_ sender: Any?) {
        super.mergeAllWindows(sender)

        // It takes an event loop cycle to merge all the windows so we set a
        // short timer to relabel the tabs (issue #1902)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.1))
            self?.terminalController?.relabelTabs()
        }
    }

    override func addTitlebarAccessoryViewController(_ childViewController: NSTitlebarAccessoryViewController) {
        super.addTitlebarAccessoryViewController(childViewController)

        // Tab bar is attached as a titlebar accessory view controller (layout bottom). We
        // can detect when it is shown or hidden by overriding add/remove and searching for
        // it. This has been verified to work on macOS 12 to 26
        if isTabBar(childViewController) {
            childViewController.identifier = Self.tabBarIdentifier
            tabBarDidAppear()
        }
        syncNewTabButton(checkTabGroup: false)
    }

    override func removeTitlebarAccessoryViewController(at index: Int) {
        if let childViewController = titlebarAccessoryViewControllers[safe: index], isTabBar(childViewController) {
            tabBarDidDisappear()
        }

        super.removeTitlebarAccessoryViewController(at: index)
        syncNewTabButton(checkTabGroup: false)
    }

    // MARK: Tab Bar

    /// This identifier is attached to the tab bar view controller when we detect it being
    /// added.
    static let tabBarIdentifier: NSUserInterfaceItemIdentifier = .init("_termiTabBar")

    func isTabBar(_ childViewController: NSTitlebarAccessoryViewController) -> Bool {
        if childViewController.identifier == nil {
            // The good case
            if childViewController.view.contains(className: "NSTabBar") {
                return true
            }

            // When a new window is attached to an existing tab group, AppKit adds
            // an empty NSView as an accessory view and adds the tab bar later. If
            // we're at the bottom and are a single NSView we assume its a tab bar.
            if childViewController.layoutAttribute == .bottom &&
                childViewController.view.className == "NSView" &&
                childViewController.view.subviews.isEmpty {
                return true
            }

            return false
        }

        // View controllers should be tagged with this as soon as possible to
        // increase our accuracy. We do this manually.
        return childViewController.identifier == Self.tabBarIdentifier
    }

    private func tabBarDidAppear() {
        // Remove our reset zoom accessory. For some reason having a SwiftUI
        // titlebar accessory causes our content view scaling to be wrong.
        // Removing it fixes it, we just need to remember to add it again later.
        if let idx = titlebarAccessoryViewControllers.firstIndex(of: resetZoomAccessory) {
            removeTitlebarAccessoryViewController(at: idx)
        }

        // We don't need to do this with the update accessory. I don't know why but
        // everything works fine.
    }

    private func tabBarDidDisappear() {
        if styleMask.contains(.titled) {
            if titlebarAccessoryViewControllers.firstIndex(of: resetZoomAccessory) == nil {
                addTitlebarAccessoryViewController(resetZoomAccessory)
            }
        }
    }

    /// Shows the one-tab + only while macOS shows no tab bar (its own + takes over). The
    /// tab bar counts as shown while its accessory is attached, even before AppKit puts
    /// the NSTabBar in it, so the two never show together. Called on accessory changes,
    /// becoming main, View > Show/Hide Tab Bar and every relabel of the tab group.
    /// `checkTabGroup` false skips `tabGroup`, which is costly to create for a new window.
    func syncNewTabButton(checkTabGroup: Bool = true) {
        let tabBarVisible = tabBarView != nil
            || titlebarAccessoryViewControllers.contains { isTabBar($0) }
            || (checkTabGroup && tabGroup?.isTabBarVisible == true)
        let hidden = !NewTabTitlebarAccessory.isShown(
            hasTitlebar: styleMask.contains(.titled),
            supported: supportsNewTabAccessory,
            tabBarVisible: tabBarVisible)
        if newTabAccessory.isHidden != hidden { newTabAccessory.isHidden = hidden }
        newTabAccessory.view.isHidden = hidden
    }

    // MARK: Tab Key Equivalents

    var keyEquivalent: String? {
        didSet {
            // When our key equivalent is set, we must update the tab label.
            guard let keyEquivalent else {
                keyEquivalentLabel.attributedStringValue = NSAttributedString()
                return
            }

            keyEquivalentLabel.attributedStringValue = NSAttributedString(
                string: "\(keyEquivalent) ",
                attributes: [
                    .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                    .foregroundColor: isKeyWindow ? NSColor.labelColor : NSColor.secondaryLabelColor,
                ])
        }
    }

    /// The label that has the key equivalent for tab views.
    private lazy var keyEquivalentLabel: NSTextField = {
        let label = NSTextField(labelWithAttributedString: NSAttributedString())
        label.setContentCompressionResistancePriority(.windowSizeStayPut, for: .horizontal)
        label.postsFrameChangedNotifications = true
        return label
    }()

    // MARK: Surface Zoom

    /// Set to true if a surface is currently zoomed to show the reset zoom button.
    var surfaceIsZoomed: Bool = false {
        didSet {
            // Show/hide our reset zoom button depending on if we're zoomed.
            // We want to show it if we are zoomed.
            resetZoomTabButton.isHidden = !surfaceIsZoomed

            Task { @MainActor in
                self.viewModel.isSurfaceZoomed = self.surfaceIsZoomed
            }
        }
    }

    private lazy var resetZoomTabButton: NSButton = generateResetZoomButton()

    private func generateResetZoomButton() -> NSButton {
        let button = NSButton()
        button.isHidden = true
        button.target = terminalController
        button.action = #selector(TerminalController.splitZoom(_:))
        button.isBordered = false
        button.allowsExpansionToolTips = true
        button.toolTip = "Reset Zoom"
        button.contentTintColor = isMainWindow ? .controlAccentColor : .secondaryLabelColor
        button.state = .on
        button.image = NSImage(named: "ResetZoom")
        button.frame = NSRect(x: 0, y: 0, width: 20, height: 20)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 20).isActive = true
        button.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return button
    }

    // MARK: Title Text

    override var title: String {
        didSet {
            // Whenever we change the window title we must also update our
            // tab title if we're using custom fonts.
            tab.attributedTitle = attributedTitle
            guard title != oldValue else { return }

            syncWindowTitleAppearance()
        }
    }

    // Used to set the titlebar font.
    var titlebarFont: NSFont? {
        didSet {
            let font = titlebarFont ?? NSFont.titleBarFont(ofSize: NSFont.systemFontSize)
            tab.attributedTitle = attributedTitle

            // We need to call this every time the font is set,
            // after entering or exiting fullscreen, or other cases,
            // AppKit will reset the font.
            syncWindowTitleAppearance(font: font)
        }
    }

    // Find the array of NSTextField responsible for displaying the titlebar's title.
    // In fullscreen mode, there'll be two of them.
    private var titlebarTextFields: [NSTextField] {
        (titlebarContainer?
            .firstDescendant(withClassName: "NSTitlebarView")?
            .descendants(withClassName: "NSTextField")
            .compactMap { $0 as? NSTextField } ?? [])
            .filter({ $0.superview?.className == "NSTitlebarView" })
    }

    // Cancellables for the frame change of the text fields in the titlebar.

    // Return a styled representation of our title property: the custom
    // titlebar font and the tab colour. Nil keeps macOS's default tab title.
    var attributedTitle: NSAttributedString? {
        let tabTitleColor = tabColor.displayColor
        guard titlebarFont != nil || tabTitleColor != nil else { return nil }

        let font = titlebarFont ?? Self.defaultTabTitleFont
        let color = tabTitleColor ?? (isKeyWindow ? NSColor.labelColor : NSColor.secondaryLabelColor)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
        ]
        return NSAttributedString(string: title, attributes: attributes)
    }

    /// The font macOS uses for tab titles, for coloured titles in the system font.
    private static let defaultTabTitleFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)

    var titlebarContainer: NSView? {
        // If we aren't fullscreen then the titlebar container is part of our window.
        if !styleMask.contains(.fullScreen) {
            return contentView?.firstViewFromRoot(withClassName: "NSTitlebarContainerView")
        }

        // If we are fullscreen, the titlebar container view is part of a separate
        // "fullscreen window", we need to find the window and then get the view.
        for window in NSApplication.shared.windows {
            // This is the private window class that contains the toolbar
            guard window.className == "NSToolbarFullScreenWindow" else { continue }

            // The parent will match our window. This is used to filter the correct
            // fullscreen window if we have multiple.
            guard window.parent == self else { continue }

            return window.contentView?.firstViewFromRoot(withClassName: "NSTitlebarContainerView")
        }

        return nil
    }

    // MARK: Positioning And Styling

    /// Update titlebarTextField's size and font
    func syncWindowTitleAppearance(font: NSFont? = nil) {
        titlebarTextFields.forEach { field in
            if let font {
                field.font = font
            }
        }

        titlebarFieldObservers.removeAll()

        // macOS 15 doesn't seem to need to adjust the frame.
        //
        // When using custom font, we always expand the frame to
        // show the text properly.
        //
        // AppKit will relayout the frame when the font changes, that's
        // why we need this hack in the first place.
        guard titlebarFont != nil else {
            return
        }

        titlebarTextFields.forEach { field in
            setWindowTitleFrameSize(field)
        }

        // We need to observe changes to make the frame correct in some cases:
        //
        // 1. Entering fullscreen mode.
        //    > Updating the frame when it's hidden doesn't seem to work.
        // 2. Exiting fullscreen mode.
        // 3. Resizing the window.
        // 3. Maybe more...

        titlebarTextFields.forEach { field in
            field.postsFrameChangedNotifications = true
            titlebarFieldObservers.observe(NSView.frameDidChangeNotification, object: field) { [weak self] in
                self?.titlebarTextFieldFrameDidChange($0)
            }
        }
    }

    private func titlebarTextFieldFrameDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        setWindowTitleFrameSize(field)
    }

    private func setWindowTitleFrameSize(_ textfield: NSTextField) {
        guard let superview = textfield.superview else { return }

        // Button group size estimate: 92.
        // Make the available space a little bit smaller.
        let fittingSize = textfield.sizeThatFits(superview.bounds.insetBy(dx: 92/2 + 6, dy: 0).size)
        // We make the frame a little bit higher so fixed-width fonts can
        // align center vertically as well.
        let properSize = CGSize(width: fittingSize.width, height: fittingSize.height * 1.1)

        guard textfield.frame.size != properSize else { return }
        textfield.frame.size = properSize
    }

    /// This is called by the controller when there is a need to reset the window appearance.
    func syncAppearance(_ surfaceConfig: Termi.SurfaceView.DerivedConfig) {
        // If our window is not visible, then we do nothing. Some things such as blurring
        // have no effect if the window is not visible. Ultimately, we'll have this called
        // at some point when a surface becomes focused.
        guard isVisible else { return }
        defer { updateColorSchemeForSurfaceTree() }

        // Basic properties
        appearance = surfaceConfig.windowAppearance
        hasShadow = surfaceConfig.macosWindowShadow

        // Window transparency only takes effect if our window is not native fullscreen.
        // In native fullscreen we disable transparency/opacity because the background
        // becomes gray and widgets show through.
        //
        // Also check if the user has overridden transparency to be fully opaque.
        let forceOpaque = terminalController?.isBackgroundOpaque ?? false
        if !styleMask.contains(.fullScreen) &&
            !forceOpaque &&
            (surfaceConfig.backgroundOpacity < 1 || surfaceConfig.backgroundBlur.isGlassStyle) {
            isOpaque = false

            // This is weird, but we don't use ".clear" because this creates a look that
            // matches Terminal.app much more closer. This lets users transition from
            // Terminal.app more easily.
            backgroundColor = .white.withAlphaComponent(0.001)

            // We don't need to set blur when using glass
            if !surfaceConfig.backgroundBlur.isGlassStyle, let appDelegate = NSApp.delegate as? AppDelegate {
                termi_set_window_background_blur(
                    appDelegate.termi.app,
                    Unmanaged.passUnretained(self).toOpaque())
            }
        } else {
            isOpaque = true

            let backgroundColor = preferredBackgroundColor ?? NSColor(surfaceConfig.backgroundColor)
            self.backgroundColor = backgroundColor.withAlphaComponent(1)
        }
    }

    /// The preferred window background color. The current window background color may not be set
    /// to this, since this is dynamic based on the state of the surface tree.
    ///
    /// This background color will include alpha transparency if set. If the caller doesn't want that,
    /// change the alpha channel again manually.
    var preferredBackgroundColor: NSColor? {
        if let terminalController, !terminalController.surfaceTree.isEmpty {
            let surface: Termi.SurfaceView?

            // If our focused surface borders the top then we prefer its background color
            if let focusedSurface = terminalController.focusedSurface,
               let treeRoot = terminalController.surfaceTree.root,
               let focusedNode = treeRoot.node(view: focusedSurface),
               treeRoot.spatial().doesBorder(side: .up, from: focusedNode) {
                surface = focusedSurface
            } else {
                // If it doesn't border the top, we use the top-left leaf
                surface = terminalController.surfaceTree.root?.leftmostLeaf()
            }

            if let surface {
                let backgroundColor = surface.backgroundColor ?? surface.derivedConfig.backgroundColor
                let alpha = surface.derivedConfig.backgroundOpacity.clamped(to: 0.001...1)
                return NSColor(backgroundColor).withAlphaComponent(alpha)
            }
        }

        let alpha = derivedConfig.backgroundOpacity.clamped(to: 0.001...1)
        return derivedConfig.backgroundColor.withAlphaComponent(alpha)
    }

    func updateColorSchemeForSurfaceTree() {
        terminalController?.updateColorSchemeForSurfaceTree()
    }

    /// Centers the window horizontally on its screen, a little above the vertical centre.
    ///
    /// `NSWindow.center()` is not used: like `setFrameOrigin`, it goes unheeded the first time it moves a
    /// transparent or tabs titlebar window that is not on screen yet (seen on macOS 27). `setFrame` works.
    func centerOnScreen() {
        guard let screen = screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let x = visible.midX - frame.width / 2
        // Like AppKit's centring, leave more room below the window than above it.
        let y = visible.minY + max(0, visible.height - frame.height) * 3 / 4
        setFrame(NSRect(origin: NSPoint(x: x.rounded(), y: y.rounded()), size: frame.size), display: false)
    }

    func setInitialWindowPosition(x: Int16?, y: Int16?) -> Bool {
        // If we don't have an X/Y then we try to use the previously saved window pos.
        guard let x = x, let y = y else {
            return false
        }

        // Prefer the screen our window is being placed on otherwise our primary screen.
        guard let screen = screen ?? NSScreen.screens.first else {
            return false
        }

        // Convert top-left coordinates to bottom-left origin using our utility extension
        let origin = screen.origin(
            fromTopLeftOffsetX: CGFloat(x),
            offsetY: CGFloat(y),
            windowSize: frame.size)

        // Clamp the origin to ensure the window stays fully visible on screen
        var safeOrigin = origin
        let vf = screen.visibleFrame
        safeOrigin.x = min(max(safeOrigin.x, vf.minX), vf.maxX - frame.width)
        safeOrigin.y = min(max(safeOrigin.y, vf.minY), vf.maxY - frame.height)

        // setFrameOrigin can go unheeded here; see centerOnScreen.
        setFrame(NSRect(origin: safeOrigin, size: frame.size), display: false)
        return true
    }

    private func hideWindowButtons() {
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
    }

    // Menus open on the main thread.
    private func menuWillOpen(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu else { return }
        configureTabContextMenuIfNeeded(menu)
    }

    // MARK: Config

    struct DerivedConfig {
        let title: String?
        let backgroundBlur: Termi.Config.BackgroundBlur
        let backgroundColor: NSColor
        let backgroundOpacity: Double
        let macosWindowButtons: Termi.MacOSWindowButtons
        let macosTitlebarStyle: Termi.Config.MacOSTitlebarStyle
        let windowCornerRadius: CGFloat

        init() {
            self.title = nil
            self.backgroundColor = NSColor.windowBackgroundColor
            self.backgroundOpacity = 1
            self.macosWindowButtons = .visible
            self.backgroundBlur = .disabled
            self.macosTitlebarStyle = .default
            self.windowCornerRadius = 16
        }

        init(_ config: Termi.Config) {
            self.title = config.title
            self.backgroundColor = NSColor(config.backgroundColor)
            self.backgroundOpacity = config.backgroundOpacity
            self.macosWindowButtons = config.macosWindowButtons
            self.backgroundBlur = config.backgroundBlur
            self.macosTitlebarStyle = config.macosTitlebarStyle

            // Set corner radius based on macos-titlebar-style
            // Native, transparent, and hidden styles use 16pt radius
            // Tabs style uses 20pt radius
            switch config.macosTitlebarStyle {
            case .tabs:
                self.windowCornerRadius = 20
            default:
                self.windowCornerRadius = 16
            }
        }
    }
}

// MARK: SwiftUI View

extension TerminalWindow {
    @Observable
    class ViewModel {
        var isSurfaceZoomed: Bool = false
        var hasToolbar: Bool = false
        var isMainWindow: Bool = true

        /// Calculates the top padding based on toolbar visibility and macOS version
        fileprivate var accessoryTopPadding: CGFloat {
            return hasToolbar ? 10 : 5
        }

        /// Space under the reset zoom button on macOS 27, where AppKit sizes a
        /// titlebar accessory to its content and pins it to the titlebar's
        /// bottom (macOS 26 pins it to the top). Puts the 20pt button's centre
        /// on the window title's centre.
        fileprivate var resetZoomBottomPadding: CGFloat {
            return hasToolbar ? 10 : 6
        }

        /// The same for the 22pt update pill: 1pt less than the 20pt reset
        /// zoom button, so both centre on the title.
        fileprivate var updatePillBottomPadding: CGFloat {
            return resetZoomBottomPadding - 1
        }

        /// Space between the update pill and the window's right edge, clear of
        /// the rounded corner; matches the reset zoom button.
        fileprivate let accessoryTrailingPadding: CGFloat = 10
    }

    struct ResetZoomAccessoryView: View {
        var viewModel: ViewModel
        let action: () -> Void

        var body: some View {
            if viewModel.isSurfaceZoomed {
                if #available(macOS 27, *) {
                    button
                        .padding(.bottom, viewModel.resetZoomBottomPadding)
                        // We always need space at the end of the titlebar
                        .padding(.trailing, 10)
                } else {
                    VStack {
                        button
                        Spacer()
                    }
                    // With a toolbar, the window title is taller, so we need more padding
                    // to properly align.
                    .padding(.top, viewModel.accessoryTopPadding)
                    // We always need space at the end of the titlebar
                    .padding(.trailing, 10)
                }
            }
        }

        private var button: some View {
            Button(action: action) {
                Image("ResetZoom")
                    .foregroundColor(viewModel.isMainWindow ? .accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .help("Reset Split Zoom")
            .frame(width: 20, height: 20)
        }
    }

    /// A pill-shaped button that displays update status and provides access to update actions.
    struct UpdateAccessoryView: View {
        var viewModel: ViewModel
        var model: UpdateViewModel

        var body: some View {
            if #available(macOS 27, *) {
                // macOS 27 pins the accessory to the titlebar's bottom.
                UpdatePill(model: model)
                    .padding(.bottom, viewModel.updatePillBottomPadding)
                    .padding(.trailing, viewModel.accessoryTrailingPadding)
            } else {
                UpdatePill(model: model)
                    .padding(.top, viewModel.accessoryTopPadding)
                    .padding(.trailing, viewModel.accessoryTrailingPadding)
            }
        }
    }

}

/// The activity mark at a tab's right end: a small spinner while a command
/// runs, an amber dot when the bell rang, a red ✗ when the last command failed.
private struct TabActivityMarkView: View {
    let mark: TabActivityMark

    var body: some View {
        Group {
            switch mark {
            case .running:
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.7)
            case .bell:
                Circle()
                    .fill(Color(red: 0.82, green: 0.60, blue: 0.13))
                    .frame(width: 6, height: 6)
            case .failed:
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Color(nsColor: .systemRed))
            case .none:
                Color.clear
            }
        }
        .frame(width: mark == .none ? 0 : 10, height: 10)
    }
}

// MARK: - Tab Context Menu

extension TerminalWindow {
    private static let closeTabsOnRightMenuItemIdentifier = NSUserInterfaceItemIdentifier("com.faran52.termi.closeTabsOnTheRightMenuItem")
    private static let changeTitleMenuItemIdentifier = NSUserInterfaceItemIdentifier("com.faran52.termi.changeTitleMenuItem")
    private static let tabColorSeparatorIdentifier = NSUserInterfaceItemIdentifier("com.faran52.termi.tabColorSeparator")

    private static let tabColorPaletteIdentifier = NSUserInterfaceItemIdentifier("com.faran52.termi.tabColorPalette")

    func configureTabContextMenuIfNeeded(_ menu: NSMenu) {
        guard isTabContextMenu(menu) else { return }

        // Get the target from an existing menu item. The native tab context menu items
        // target the specific window/controller that was right-clicked, not the focused one.
        // We need to use that same target so validation and action use the correct tab.
        let targetController = menu.items
            .first { $0.action == NSSelectorFromString("performClose:") }
            .flatMap { $0.target as? NSWindow }
            .flatMap { $0.windowController as? TerminalController }

        // Close tabs to the right
        let item = NSMenuItem(title: "Close Tabs to the Right", action: #selector(TerminalController.closeTabsOnTheRight(_:)), keyEquivalent: "")
        item.identifier = Self.closeTabsOnRightMenuItemIdentifier
        item.target = targetController
        item.setImageIfDesired(systemSymbolName: "xmark")
        if menu.insertItem(item, after: NSSelectorFromString("performCloseOtherTabs:")) == nil,
           menu.insertItem(item, after: NSSelectorFromString("performClose:")) == nil {
            menu.addItem(item)
        }

        // Other close items should have the xmark to match Safari on macOS 26
        for menuItem in menu.items {
            if menuItem.action == NSSelectorFromString("performClose:") ||
                menuItem.action == NSSelectorFromString("performCloseOtherTabs:") {
                menuItem.setImageIfDesired(systemSymbolName: "xmark")
            }
        }

        appendTabModifierSection(to: menu, target: targetController)
    }

    private func isTabContextMenu(_ menu: NSMenu) -> Bool {
        guard NSApp.keyWindow === self else { return false }

        // These selectors must all exist for it to be a tab context menu.
        let requiredSelectors: Set<String> = [
            "performClose:",
            "performCloseOtherTabs:",
            "moveTabToNewWindow:",
            "toggleTabOverview:"
        ]

        let selectorNames = Set(menu.items.compactMap { $0.action }.map { NSStringFromSelector($0) })
        return requiredSelectors.isSubset(of: selectorNames)
    }

    private func appendTabModifierSection(to menu: NSMenu, target: TerminalController?) {
        menu.removeItems(withIdentifiers: [
            Self.tabColorSeparatorIdentifier,
            Self.changeTitleMenuItemIdentifier,
            Self.tabColorPaletteIdentifier
        ])

        let separator = NSMenuItem.separator()
        separator.identifier = Self.tabColorSeparatorIdentifier
        menu.addItem(separator)

        // Rename Tab...
        let changeTitleItem = NSMenuItem(title: "Rename Tab...", action: #selector(TerminalWindow.renameTabFromContextMenu(_:)), keyEquivalent: "")
        changeTitleItem.identifier = Self.changeTitleMenuItemIdentifier
        changeTitleItem.target = self
        changeTitleItem.representedObject = target?.window
        changeTitleItem.setImageIfDesired(systemSymbolName: "pencil.line")
        menu.addItem(changeTitleItem)

        let paletteItem = NSMenuItem()
        paletteItem.identifier = Self.tabColorPaletteIdentifier
        paletteItem.view = makeTabColorPaletteView(
            selectedColor: (target?.window as? TerminalWindow)?.tabColor ?? .none
        ) { [weak target] color in
            (target?.window as? TerminalWindow)?.tabColor = color
        }
        menu.addItem(paletteItem)
    }
}

@MainActor
private func makeTabColorPaletteView(
    selectedColor: TerminalTabColor,
    selectionHandler: @escaping (TerminalTabColor) -> Void
) -> NSView {
    let hostingView = NSHostingView(rootView: TabColorMenuView(
        selectedColor: selectedColor,
        onSelect: selectionHandler
    ))
    hostingView.frame.size = hostingView.intrinsicContentSize
    return hostingView
}
