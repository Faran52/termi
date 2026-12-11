import AppKit

// MARK: Termi Delegate

/// This implements the Termi app delegate protocol which is used by the Termi
/// APIs for app-global information.
extension AppDelegate: Termi.Delegate {
    func termiSurface(id: UUID) -> Termi.SurfaceView? {
        for window in NSApp.windows {
            guard let controller = window.windowController as? BaseTerminalController else {
                continue
            }

            for surface in controller.surfaceTree where surface.id == id {
                return surface
            }
        }

        return nil
    }
}
