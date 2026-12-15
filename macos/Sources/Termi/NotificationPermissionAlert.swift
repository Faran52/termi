import AppKit

/// Tells the user, once per launch, that a program in the terminal tried to show a
/// notification but macOS doesn't allow Termi to, and offers to open the settings.
@MainActor
enum NotificationPermissionAlert {
    private static var shown = false

    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!

    static func showOnce() {
        guard !shown else { return }
        shown = true

        let alert = NSAlert()
        alert.messageText = "Termi can't show notifications"
        alert.informativeText = """
            A program in the terminal sent a notification, but macOS doesn't allow \
            Termi to show notifications. Turn on Allow Notifications for Termi in \
            System Settings > Notifications.
            """
        alert.addButton(withTitle: "Open Notification Settings")
        alert.addButton(withTitle: "Not Now")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(settingsURL)
        }
    }
}
