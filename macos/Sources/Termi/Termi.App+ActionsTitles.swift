import AppKit
import TermiKit

/// Action handlers for titles and the working directory.
extension Termi.App {
    static func setTitle(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_set_title_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set title does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let title = String(cString: v.title!, encoding: .utf8) else { return }
            surfaceView.setTitle(title)

        default:
            assertionFailure()
        }
    }

    static func setTabTitle(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_set_title_s
    ) -> Bool {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("set tab title does nothing with an app target")
            return false

        case TERMI_TARGET_SURFACE:
            guard let title = String(cString: v.title!, encoding: .utf8) else { return false }
            let titleOverride = title.isEmpty ? nil : title
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            guard let window = surfaceView.window,
                  let controller = window.windowController as? BaseTerminalController
            else { return false }
            controller.titleOverride = titleOverride
            return true

        default:
            assertionFailure()
            return false
        }
    }

    static func copyTitleToClipboard(
        _ app: termi_app_t,
        target: termi_target_s) -> Bool {
        switch target.tag {
        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            let title = surfaceView.title
            if title.isEmpty { return false }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.setString(title, forType: .string)
            return true

        default:
            return false
        }
    }

    static func promptTitle(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_prompt_title_e) -> Bool {
        let promptTitle = Termi.Action.PromptTitle(v)
        switch promptTitle {
        case .surface:
            switch target.tag {
            case TERMI_TARGET_APP:
                Termi.logger.warning("set title prompt does nothing with an app target")
                return false

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                surfaceView.promptTitle()
                return true

            default:
                assertionFailure()
                return false
            }

        case .tab:
            switch target.tag {
            case TERMI_TARGET_APP:
                guard let window = NSApp.mainWindow ?? NSApp.keyWindow,
                      let controller = window.windowController as? BaseTerminalController
                else { return false }
                controller.promptTabTitle()
                return true

            case TERMI_TARGET_SURFACE:
                guard let surface = target.target.surface else { return false }
                guard let surfaceView = self.surfaceView(from: surface) else { return false }
                guard let window = surfaceView.window,
                      let controller = window.windowController as? BaseTerminalController
                else { return false }
                controller.promptTabTitle()
                return true

            default:
                assertionFailure()
                return false
            }
        }
    }

    static func pwdChanged(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_pwd_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("pwd change does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let pwd = String(cString: v.pwd!, encoding: .utf8) else { return }
            surfaceView.pwd = pwd

        default:
            assertionFailure()
        }
    }
}
