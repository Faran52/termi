import AppKit

class DockTilePlugin: NSObject, NSDockTilePlugIn {
    // WARNING: An instance of this class is alive as long as Termi's icon is
    // in the doc (running or not!), so keep any state and processing to a
    // minimum to respect resource usage.

    private let pluginBundle = Bundle(for: DockTilePlugin.self)

    // Separate defaults based on debug vs release builds so we can test icons
    // without messing up releases.
    #if DEBUG
    private let termiUserDefaults = UserDefaults(suiteName: "com.faran52.termi.debug")
    #else
    private let termiUserDefaults = UserDefaults(suiteName: "com.faran52.termi")
    #endif

    /// The dock tile whose icon follows Termi's icon setting.
    private var dockTile: NSDockTile?

    /// The primary NSDockTilePlugin function.
    func setDockTile(_ dockTile: NSDockTile?) {
        // If no dock tile or no access to Termi defaults, we can't do anything.
        let center = DistributedNotificationCenter.default()
        center.removeObserver(self, name: .termiIconDidChange, object: nil)
        self.dockTile = dockTile
        guard let dockTile, let termiUserDefaults else { return }

        // Try to restore the previous icon on launch.
        iconDidChange(termiUserDefaults.appIcon, dockTile: dockTile)

        // Setup a new observer for when the icon changes so we can update. This message
        // is sent by the primary Termi app.
        center.addObserver(
            self,
            selector: #selector(termiIconDidChange(_:)),
            name: .termiIconDidChange,
            object: nil)
    }

    @objc private func termiIconDidChange(_ notification: Notification) {
        guard let dockTile else { return }
        iconDidChange(termiUserDefaults?.appIcon, dockTile: dockTile)
    }

    private func iconDidChange(_ newIcon: AppIcon?, dockTile: NSDockTile) {
        guard let appIcon = newIcon?.image(in: pluginBundle) else {
            resetIcon(dockTile: dockTile)
            return
        }

        dockTile.setIcon(appIcon)
    }

    /// Reset the application icon and dock tile icon to the default.
    private func resetIcon(dockTile: NSDockTile) {
        dockTile.setIcon(nil)
    }
}

private extension NSDockTile {
    func setIcon(_ newIcon: NSImage?) {
        // Update the Dock tile on the main thread.
        DispatchQueue.main.async {
            guard let newIcon else {
                self.contentView = nil
                self.display()
                return
            }
            let iconView = NSImageView(frame: CGRect(origin: .zero, size: self.size))
            iconView.wantsLayer = true
            iconView.image = newIcon
            self.contentView = iconView
            self.display()
        }
    }
}

// This is required because of the DispatchQueue call above. This doesn't
// feel right but I don't know a better way to solve this.
extension NSDockTile: @unchecked @retroactive Sendable {}
