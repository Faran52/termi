import AppKit

extension NSAlert {
    /// Show the alert as a sheet on `window`, or app-modal when there is no window,
    /// and return the button the user chose.
    @MainActor
    func present(over window: NSWindow?) async -> NSApplication.ModalResponse {
        guard let window else { return runModal() }
        return await beginSheetModal(for: window)
    }

    static func reviewWindowsAlert(
        messageText: String,
        informativeText: String = "If you don't review your windows, any running processes will be terminated",
        terminateNowButtonTitle: String = "Terminate Processes"
    ) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = messageText
        alert.informativeText = informativeText
        alert.addButton(withTitle: "Review Windows...")
        alert.addButton(withTitle: terminateNowButtonTitle)
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning

        return alert
    }
}
