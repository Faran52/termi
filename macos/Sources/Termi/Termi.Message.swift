import Foundation
import SwiftUI
import TermiKit

/// Typed `NotificationCenter` messages posted inside the app, all delivered on the main actor.
///
/// Messages about one surface use the surface as their subject: post them with
/// `NotificationCenter.default.post(message, subject: message.surface)` and observe them for every
/// surface (`of: nil`) or for one (`of: surfaceView`). Messages that can also target the whole app
/// (`surface == nil`) are posted without a subject in that case.
extension Termi {
    enum Message {}
}

extension Termi.Message {
    typealias SurfaceView = Termi.SurfaceView

    // MARK: App and surface configuration

    /// The configuration changed. `surface` is nil for the app-wide configuration.
    struct ConfigDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView?
        let config: Termi.Config
    }

    /// A terminal color changed on a surface.
    struct ColorDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let change: Termi.Action.ColorChange
    }

    // MARK: Windows and tabs

    /// New window, from `surface` (inheriting its configuration) or app-wide when nil.
    struct NewWindow: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView?
        let config: Termi.SurfaceConfiguration?
    }

    /// New tab, from `surface` (inheriting its configuration) or app-wide when nil.
    struct NewTab: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView?
        let config: Termi.SurfaceConfiguration?
    }

    struct MoveTab: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let action: Termi.Action.MoveTab
    }

    struct GotoTab: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let tab: termi_action_goto_tab_e
    }

    struct CloseTab: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct CloseOtherTabs: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct CloseTabsOnTheRight: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct CloseWindow: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    /// Resize the surface's window to its default size.
    struct ResetWindowSize: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct ToggleFullscreen: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let mode: FullscreenMode
    }

    struct ToggleMaximize: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct ToggleCommandPalette: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    /// Bring the surface's window to the front without activating the app.
    struct PresentTerminal: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    // MARK: Splits

    struct NewSplit: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let direction: termi_action_split_direction_e
        let config: Termi.SurfaceConfiguration?
    }

    /// Close `surface`, asking first when its process is still running.
    struct CloseSurface: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let processAlive: Bool
    }

    struct FocusSplit: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let direction: Termi.SplitFocusDirection
    }

    struct ToggleSplitZoom: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct ResizeSplit: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let direction: Termi.SplitResizeDirection
        let amount: UInt16
    }

    struct EqualizeSplits: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    /// A surface drag ended outside every window, at `point` in screen coordinates.
    struct SurfaceDragEndedNoTarget: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let point: NSPoint
    }

    // MARK: Surface state

    struct BellDidRing: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct SelectionDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct ReadonlyDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let readonly: Bool
    }

    struct ScrollbarDidUpdate: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let scrollbar: Termi.Action.Scrollbar
    }

    /// Focus the surface's search field.
    struct SearchFocus: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    /// Show, hide or toggle the surface's inspector.
    struct ControlInspector: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let mode: termi_action_inspector_e
    }

    struct RendererHealthDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let health: termi_action_renderer_health_e
    }

    /// A key sequence continued; `key` is the trigger's shortcut when it has one.
    struct KeySequenceDidContinue: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let key: KeyboardShortcut?
    }

    struct KeySequenceDidEnd: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
    }

    struct KeyTableDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = SurfaceView
        let surface: SurfaceView
        let action: Termi.Action.KeyTable
    }

    // MARK: Windows (subjects other than a surface)

    /// A terminal window's aggregate bell state changed.
    struct WindowBellDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = BaseTerminalController
        let controller: BaseTerminalController
        let hasBell: Bool
    }

    /// The quick terminal was shown or hidden.
    struct QuickTerminalVisibilityDidChange: NotificationCenter.MainActorMessage {
        typealias Subject = QuickTerminalController
        let controller: QuickTerminalController
    }

    /// A terminal window is about to close.
    struct TerminalWindowWillClose: NotificationCenter.MainActorMessage {
        typealias Subject = TerminalWindow
        let window: TerminalWindow
    }

    /// A fullscreen style finished leaving fullscreen.
    struct FullscreenDidExit: NotificationCenter.MainActorMessage {
        typealias Subject = FullscreenBase
        let fullscreen: FullscreenBase
    }
}
