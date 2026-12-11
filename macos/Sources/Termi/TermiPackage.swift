import os
import SwiftUI
import TermiKit

// MARK: C Extensions

extension Termi {
    // The user notification category identifier
    static let userNotificationCategory = "com.faran52.termi.userNotification"

    // The user notification "Show" action
    static let userNotificationActionShow = "com.faran52.termi.userNotification.Show"
}

// MARK: Build Info

extension Termi {
    struct Info {
        var mode: termi_build_mode_e
        var version: String
    }

    static var info: Info {
        let raw = termi_info()
        let version = NSString(
            bytes: raw.version,
            length: Int(raw.version_len),
            encoding: NSUTF8StringEncoding
        ) ?? "unknown"

        return Info(mode: raw.build_mode, version: String(version))
    }
}

// MARK: General Helpers

extension Termi {
    enum LaunchSource: String {
        case cli
        case app
        case zig_run
    }

    /// Returns the mechanism that launched the app. This is based on an env var so
    /// its up to the env var being set in the correct circumstance.
    static var launchSource: LaunchSource {
        guard let envValue = ProcessInfo.processInfo.environment["TERMI_MAC_LAUNCH_SOURCE"] else {
            // We default to the CLI because the app bundle always sets the
            // source. If its unset we assume we're in a CLI environment.
            return .cli
        }

        // If the env var is set but its unknown then we default back to the app.
        return LaunchSource(rawValue: envValue) ?? .app
    }
}

// MARK: Swift Types for C Types

extension Termi {
    class AllocatedString {
        private let cString: termi_string_s

        init(_ c: termi_string_s) {
            self.cString = c
        }

        var string: String {
            guard let ptr = cString.ptr else { return "" }
            let data = Data(bytes: ptr, count: Int(cString.len))
            return String(data: data, encoding: .utf8) ?? ""
        }

        deinit {
            termi_string_free(cString)
        }
    }
}

extension Termi {
    enum SetFloatWIndow {
        case on
        case off
        case toggle

        static func from(_ c: termi_action_float_window_e) -> Self? {
            switch c {
            case TERMI_FLOAT_WINDOW_ON:
                return .on

            case TERMI_FLOAT_WINDOW_OFF:
                return .off

            case TERMI_FLOAT_WINDOW_TOGGLE:
                return .toggle

            default:
                return nil
            }
        }
    }

    enum SetSecureInput {
        case on
        case off
        case toggle

        static func from(_ c: termi_action_secure_input_e) -> Self? {
            switch c {
            case TERMI_SECURE_INPUT_ON:
                return .on

            case TERMI_SECURE_INPUT_OFF:
                return .off

            case TERMI_SECURE_INPUT_TOGGLE:
                return .toggle

            default:
                return nil
            }
        }
    }

    /// An enum that is used for the directions that a split focus event can change.
    enum SplitFocusDirection {
        case previous, next, up, down, left, right

        /// Initialize from a Termi API enum.
        static func from(direction: termi_action_goto_split_e) -> Self? {
            switch direction {
            case TERMI_GOTO_SPLIT_PREVIOUS:
                return .previous

            case TERMI_GOTO_SPLIT_NEXT:
                return .next

            case TERMI_GOTO_SPLIT_UP:
                return .up

            case TERMI_GOTO_SPLIT_DOWN:
                return .down

            case TERMI_GOTO_SPLIT_LEFT:
                return .left

            case TERMI_GOTO_SPLIT_RIGHT:
                return .right

            default:
                return nil
            }
        }

        func toNative() -> termi_action_goto_split_e {
            switch self {
            case .previous:
                return TERMI_GOTO_SPLIT_PREVIOUS

            case .next:
                return TERMI_GOTO_SPLIT_NEXT

            case .up:
                return TERMI_GOTO_SPLIT_UP

            case .down:
                return TERMI_GOTO_SPLIT_DOWN

            case .left:
                return TERMI_GOTO_SPLIT_LEFT

            case .right:
                return TERMI_GOTO_SPLIT_RIGHT
            }
        }
    }

    /// Enum used for resizing splits. This is the direction the split divider will move.
    enum SplitResizeDirection {
        case up, down, left, right

        static func from(direction: termi_action_resize_split_direction_e) -> Self? {
            switch direction {
            case TERMI_RESIZE_SPLIT_UP:
                return .up
            case TERMI_RESIZE_SPLIT_DOWN:
                return .down
            case TERMI_RESIZE_SPLIT_LEFT:
                return .left
            case TERMI_RESIZE_SPLIT_RIGHT:
                return .right
            default:
                return nil
            }
        }

        func toNative() -> termi_action_resize_split_direction_e {
            switch self {
            case .up:
                return TERMI_RESIZE_SPLIT_UP
            case .down:
                return TERMI_RESIZE_SPLIT_DOWN
            case .left:
                return TERMI_RESIZE_SPLIT_LEFT
            case .right:
                return TERMI_RESIZE_SPLIT_RIGHT
            }
        }
    }
}

// MARK: SplitFocusDirection Extensions

extension Termi.SplitFocusDirection {
    /// Convert to a SplitTree.FocusDirection for the given ViewType.
    func toSplitTreeFocusDirection<ViewType>() -> SplitTree<ViewType>.FocusDirection {
        switch self {
        case .previous:
            return .previous

        case .next:
            return .next

        case .up:
            return .spatial(.up)

        case .down:
            return .spatial(.down)

        case .left:
            return .spatial(.left)

        case .right:
            return .spatial(.right)
        }
    }
}

extension Termi {
    /// One representation of clipboard contents. The data is binary-safe;
    /// textual consumers use `string`.
    struct ClipboardContent {
        let mime: String
        let data: Data

        /// The data as text, if it is valid UTF-8.
        var string: String? { String(data: data, encoding: .utf8) }

        static func from(content: termi_clipboard_content_s) -> ClipboardContent? {
            guard let mimePtr = content.mime,
                  let dataPtr = content.data else {
                return nil
            }

            let data: Data = if content.len > 0 {
                Data(bytes: dataPtr, count: content.len)
            } else {
                Data()
            }

            return ClipboardContent(
                mime: String(cString: mimePtr),
                data: data
            )
        }
    }

    /// Enum for the macos-window-buttons config option
    enum MacOSWindowButtons: String {
        case visible
        case hidden
    }

    /// Enum for the macos-titlebar-proxy-icon config option
    enum MacOSTitlebarProxyIcon: String {
        case visible
        case hidden
    }

    /// Enum for auto-update-channel config option
    enum AutoUpdateChannel: String {
        case tip
        case stable
    }
}

// Make the input enum hashable.
extension termi_input_key_e: @retroactive Hashable {}
