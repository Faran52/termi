// This file contains the configuration types for Termi so that alternate targets
// can get typed information without depending on all the dependencies of TermiKit.

extension Termi {
    /// A configuration path value that may be optional or required.
    struct ConfigPath: Sendable {
        let path: String
        let optional: Bool
    }

    /// macos-icon
    enum MacOSIcon: String, Sendable {
        case official
        case custom
    }
}
