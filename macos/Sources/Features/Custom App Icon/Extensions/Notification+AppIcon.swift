import AppKit

extension Notification.Name {
    /// Distributed Notification for DockTilePlugin to update icon
    ///
    /// Termi -> DockTilePlugin
    static let termiIconDidChange = Notification.Name("com.faran52.termi.iconDidChange")
}
