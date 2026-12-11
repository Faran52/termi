import AppKit
import System

/// A user-chosen app icon, set by `macos-icon = custom`.
enum AppIcon: Equatable, Codable, Sendable {
    /// Save full image data to avoid sandboxing issues
    case custom(_ iconFile: Data)

#if !DOCK_TILE_PLUGIN
    init?(config: Termi.Config) {
        switch config.macosIcon {
        case .official:
            return nil
        case .custom:
            guard let data = try? Data(contentsOf: URL(filePath: config.macosCustomIcon, relativeTo: nil)) else {
                return nil
            }
            self = .custom(data)
        }
    }
#endif

    func image(in bundle: Bundle) -> NSImage? {
        switch self {
        case let .custom(file):
            return NSImage(data: file)
        }
    }
}

#if !DOCK_TILE_PLUGIN
/// Making sure that `NSWorkspace.shared.setIcon` executes on only one thread at a time
actor AppIconUpdater {
    func update(icon: AppIcon?) {
        UserDefaults.termi.appIcon = icon
        // Notify DockTilePlugin to update dock icon
        DistributedNotificationCenter.default()
            .postNotificationName(
                .termiIconDidChange,
                object: nil,
                userInfo: nil,
                deliverImmediately: true,
            )

        NSWorkspace.shared.setIcon(
            icon?.image(in: .main),
            forFile: Bundle.main.bundlePath,
        )
        NSWorkspace.shared.noteFileSystemChanged(Bundle.main.bundlePath)
    }
}
#endif
