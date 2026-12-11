import AppKit

extension Notification.Name {
    /// Distributed Notification for DockTilePlugin to update icon
    ///
    /// Termi -> DockTilePlugin (distributed notifications are named, not typed).
    static let termiIconDidChange = Notification.Name("com.faran52.termi.iconDidChange") // swiftlint:disable:this no_notification_name
}
