import Foundation

extension Termi {
    /// This is a delegate that should be applied to your global app delegate for TermiKit
    /// to perform app-global operations.
    @MainActor
    protocol Delegate {
        /// Look up a surface within the application by ID.
        func termiSurface(id: UUID) -> SurfaceView?
    }
}
