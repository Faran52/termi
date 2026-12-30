import AppKit
import SwiftUI

/// Owns the Settings window (Termi > Settings…, Cmd+,).
@MainActor
final class SettingsController: NSWindowController, NSWindowDelegate {
    static let shared = SettingsController()

    private var model: SettingsModel?

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true)
        window.title = "Settings"
        // The page title is drawn over the content, centred above the groups, and the sidebar
        // runs up under the traffic lights. The empty toolbar keeps the tall titlebar, so the
        // traffic lights sit inside the sidebar as in System Settings.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbar = NSToolbar(identifier: "TermiSettings")
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("TermiSettings")
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Shows the window, re-reading settings.json in case it was edited by hand.
    func show() {
        guard let window else { return }
        if let model {
            model.load()
        } else {
            let model = SettingsModel(
                fileURL: Self.fileURL(),
                onSave: { Self.app?.reloadConfig() },
                onPreviewTheme: { name in
                    if let name { Self.app?.previewTheme(name) } else { Self.app?.reloadConfig() }
                })
            self.model = model
            window.contentViewController = NSHostingController(rootView: SettingsView(
                model: model,
                actions: SettingsActions(
                    openFile: { Self.app?.openConfigFile() },
                    reload: { Self.app?.reloadConfig() },
                    showErrors: {
                        let errors = ConfigurationErrorsController.sharedInstance
                        errors.errors = Self.app?.config.errors ?? []
                        if !errors.errors.isEmpty { errors.showWindow(nil) }
                    },
                    errorCount: { Self.app?.config.errors.count ?? 0 })))
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        model?.endThemePreview()
        model?.saveNow()
    }

    // This is called when "escape" is pressed.
    @objc func cancel(_ sender: Any?) {
        window?.performClose(sender)
    }

    private static var app: Termi.App? {
        (NSApp.delegate as? AppDelegate)?.termi
    }

    private static func fileURL() -> URL {
        URL(fileURLWithPath: app?.configFilePath ?? "")
    }
}
