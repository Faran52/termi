import AppKit

/// The round "+" at the right end of the title bar while the window shows no tab
/// bar (one tab, locked design .termi/final-look.html). Once macOS shows its tab
/// bar, its own + takes over and this one hides.
///
/// Plain AppKit on purpose: a SwiftUI titlebar accessory upsets the content view
/// scaling while the tab bar is shown (see `TerminalWindow.tabBarDidAppear`).
final class NewTabTitlebarAccessory: NSTitlebarAccessoryViewController {
    /// Whether the button shows: the window has a title bar that supports it and
    /// macOS isn't showing its own tab bar (which brings its own +).
    static func isShown(hasTitlebar: Bool, supported: Bool, tabBarVisible: Bool) -> Bool {
        hasTitlebar && supported && !tabBarVisible
    }

    /// Diameter of the round button, from the locked design.
    private static let diameter: CGFloat = 24

    /// Runs when the button is clicked; opens a new tab like ⌘T.
    private let onNewTab: @MainActor () -> Void

    init(onNewTab: @escaping @MainActor () -> Void) {
        self.onNewTab = onNewTab
        super.init(nibName: nil, bundle: nil)
        layoutAttribute = .right
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func loadView() {
        let button = NSButton(
            image: NSImage(systemSymbolName: "plus", accessibilityDescription: "New Tab") ?? NSImage(),
            target: self,
            action: #selector(newTab(_:)))
        button.bezelStyle = .circular
        button.controlSize = .regular
        button.imageScaling = .scaleProportionallyDown
        button.symbolConfiguration = .init(pointSize: 12, weight: .medium)
        button.contentTintColor = .secondaryLabelColor
        button.toolTip = "New Tab (⌘T)"
        button.setAccessibilityLabel("New Tab")
        button.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView(frame: NSRect(x: 0, y: 0, width: Self.diameter + 12, height: Self.diameter))
        container.addSubview(button)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: Self.diameter),
            button.heightAnchor.constraint(equalToConstant: Self.diameter),
            button.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            button.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
        ])
        view = container
    }

    @objc private func newTab(_ sender: Any?) {
        onNewTab()
    }
}
