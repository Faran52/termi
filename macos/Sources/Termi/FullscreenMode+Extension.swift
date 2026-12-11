import TermiKit

extension FullscreenMode {
    /// Initialize from a Termi fullscreen action.
    static func from(termi: termi_action_fullscreen_e) -> Self? {
        return switch termi {
        case TERMI_FULLSCREEN_NATIVE:
                .native

        case TERMI_FULLSCREEN_MACOS_NON_NATIVE:
                .nonNative

        case TERMI_FULLSCREEN_MACOS_NON_NATIVE_VISIBLE_MENU:
                .nonNativeVisibleMenu

        case TERMI_FULLSCREEN_MACOS_NON_NATIVE_PADDED_NOTCH:
                .nonNativePaddedNotch

        default:
            nil
        }
    }
}
