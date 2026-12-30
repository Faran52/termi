import AppKit
import TermiKit

/// Action handlers for splits.
extension Termi.App {
    static func newSplit(
        _ app: termi_app_t,
        target: termi_target_s,
        direction: termi_action_split_direction_e) {
        switch target.tag {
        case TERMI_TARGET_APP:
            // New split does nothing with an app target
            Termi.logger.warning("new split does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            NotificationCenter.default.post(Termi.Message.NewSplit(surface: surfaceView, direction: direction, config: Termi.SurfaceConfiguration(from: termi_surface_inherited_config(surface, TERMI_SURFACE_CONTEXT_SPLIT))), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func gotoSplit(
        _ app: termi_app_t,
        target: termi_target_s,
        direction: termi_action_goto_split_e) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("goto split does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                guard let controller = surfaceView.window?.windowController as? BaseTerminalController else { return false }

                // If the window has no splits, the action is not performable
                guard controller.surfaceTree.isSplit else { return false }

                // Convert the C API direction to our Swift type
                guard let splitDirection = Termi.SplitFocusDirection.from(direction: direction) else { return false }

                // Find the current node in the tree
                guard let targetNode = controller.surfaceTree.root?.node(view: surfaceView) else { return false }

                // Check if a split actually exists in the target direction before
                // returning true. This ensures performable keybinds only consume
                // the key event when we actually perform navigation.
                let focusDirection: SplitTree<Termi.SurfaceView>.FocusDirection = splitDirection.toSplitTreeFocusDirection()
                guard controller.surfaceTree.focusTarget(for: focusDirection, from: targetNode) != nil else {
                    return false
                }

                // We have a valid target, post the notification to perform the navigation
                NotificationCenter.default.post(Termi.Message.FocusSplit(surface: surfaceView, direction: splitDirection), subject: surfaceView)

                return true

            default:
                assertionFailure()
                return false
            }
    }

    static func resizeSplit(
        _ app: termi_app_t,
        target: termi_target_s,
        resize: termi_action_resize_split_s) -> Bool {
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("resize split does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                guard let controller = surfaceView.window?.windowController as? BaseTerminalController else { return false }

                // If the window has no splits, the action is not performable
                guard controller.surfaceTree.isSplit else { return false }

                guard let resizeDirection = Termi.SplitResizeDirection.from(direction: resize.direction) else { return false }
                NotificationCenter.default.post(Termi.Message.ResizeSplit(surface: surfaceView, direction: resizeDirection, amount: resize.amount), subject: surfaceView)
                return true

            default:
                assertionFailure()
                return false
            }
    }

    static func equalizeSplits(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("equalize splits does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.EqualizeSplits(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func toggleSplitZoom(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("toggle split zoom does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            guard let controller = surfaceView.window?.windowController as? BaseTerminalController else { return false }

            // If the window has no splits, the action is not performable
            guard controller.surfaceTree.isSplit else { return false }

            NotificationCenter.default.post(Termi.Message.ToggleSplitZoom(surface: surfaceView), subject: surfaceView)
            return true

        default:
            assertionFailure()
            return false
        }
    }
}
