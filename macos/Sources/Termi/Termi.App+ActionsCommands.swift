import AppKit
import UserNotifications
import TermiKit

/// Action handlers for what programs report: bells, notifications, commands, progress.
extension Termi.App {
    static func ringBell(
        _ app: termi_app_t,
        target: termi_target_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            // Technically we could still request app attention here but there
            // are no known cases where the bell is rang with an app target so
            // I think its better to warn.
            Termi.logger.warning("ring bell does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            NotificationCenter.default.post(Termi.Message.BellDidRing(surface: surfaceView), subject: surfaceView)

        default:
            assertionFailure()
        }
    }

    static func showDesktopNotification(
        _ app: termi_app_t,
        target: termi_target_s,
        n: termi_action_desktop_notification_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("desktop notification does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let title = String(cString: n.title!, encoding: .utf8) else { return }
            guard let body = String(cString: n.body!, encoding: .utf8) else { return }
            showDesktopNotification(surfaceView, title: title, body: body)

        default:
            assertionFailure()
        }
    }

    static func showDesktopNotification(
        _ surfaceView: Termi.SurfaceView,
        title: String,
        body: String,
        requireFocus: Bool = true) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { _, error in
            if let error = error {
                Termi.logger.error("Error while requesting notification authorization: \(error, privacy: .public)")
            }
        }

        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else {
                if settings.authorizationStatus == .denied {
                    Task { @MainActor in NotificationPermissionAlert.showOnce() }
                }
                return
            }
            // The settings callback runs off the main thread.
            Task { @MainActor in
                surfaceView.showUserNotification(
                    title: title,
                    body: body,
                    requireFocus: requireFocus
                )
            }
        }
    }

    static func commandStarted(_ app: termi_app_t, target: termi_target_s) {
        guard target.tag == TERMI_TARGET_SURFACE,
              let surface = target.target.surface,
              let surfaceView = self.surfaceView(from: surface) else { return }
        surfaceView.commandStatus.start()
        surfaceView.dismissClaudeResume()
    }

    static func commandHeader(_ app: termi_app_t, target: termi_target_s, v: termi_action_command_header_s) {
        guard target.tag == TERMI_TARGET_SURFACE,
              let surface = target.target.surface,
              let surfaceView = self.surfaceView(from: surface) else { return }
        let command = v.command.map { String(cString: $0) } ?? ""
        surfaceView.commandHeader = command.isEmpty ? nil : command
    }

    static func commandFinished(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_command_finished_s
    ) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("command finished does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }

            // Tabs and the attach bar show the last command's result.
            surfaceView.commandStatus.finish(
                exitCode: v.exit_code < 0 ? nil : Int(v.exit_code),
                duration: .nanoseconds(v.duration))

            // Determine if we even care about command finish notifications
            guard let config = (NSApplication.shared.delegate as? AppDelegate)?.termi.config else { return }
            switch config.notifyOnCommandFinish {
            case .never:
                return

            case .unfocused:
                if surfaceView.focused { return }

            case .always:
                break
            }

            // Determine if the command was slow enough
            let duration = Duration.nanoseconds(v.duration)
            guard Duration.nanoseconds(v.duration) >= config.notifyOnCommandFinishAfter else { return }

            let actions = config.notifyOnCommandFinishAction

            if actions.contains(.bell) {
                NotificationCenter.default.post(Termi.Message.BellDidRing(surface: surfaceView), subject: surfaceView)
            }

            if actions.contains(.notify) {
                let title: String
                if v.exit_code < 0 {
                    title = "Command Finished"
                } else if v.exit_code == 0 {
                    title = "Command Succeeded"
                } else {
                    title = "Command Failed"
                }

                let body: String
                let formattedDuration = duration.formatted(
                    .units(
                        allowed: [.hours, .minutes, .seconds, .milliseconds],
                        width: .abbreviated,
                        fractionalPart: .hide
                    )
                )
                if v.exit_code < 0 {
                    body = "Command took \(formattedDuration)."
                } else {
                    body = "Command took \(formattedDuration) and exited with code \(v.exit_code)."
                }

                showDesktopNotification(
                    surfaceView,
                    title: title,
                    body: body,
                    requireFocus: false
                )
            }

        default:
            assertionFailure()
        }
    }

    /// Notifies that a program such as Claude Code finished its answer and waits, unless
    /// the user is looking at it.
    static func programFinishedTurn(_ surfaceView: Termi.SurfaceView) {
        guard let config = (NSApp.delegate as? AppDelegate)?.termi.config,
              config.desktopNotifications, config.notifyOnAgentFinish else { return }
        // An unselected tab's window isn't visible, nor is one behind other windows.
        let isVisible = surfaceView.window?.occlusionState.contains(.visible) == true
        guard !NSApp.isActive || !isVisible else { return }

        let program = surfaceView.commandStatus.running?.command
            .flatMap { $0.split(whereSeparator: \.isWhitespace).first?.split(separator: "/").last }
        showDesktopNotification(
            surfaceView,
            title: program.map { "\($0) finished" } ?? "Finished",
            body: "It is waiting for you.",
            requireFocus: false)
    }

    static func showChildExited(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_surface_message_childexited_s,
    ) -> Bool {
        switch target.tag {
        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return false }
            guard let surfaceView = self.surfaceView(from: surface) else { return false }
            // We handle this when the window is visible and timetime_ms is greater than 0,
            // which will rule out exit codes on launch
            guard surfaceView.window != nil, v.timetime_ms > 0 else { return false }
            guard let config = (NSApplication.shared.delegate as? AppDelegate)?.termi.config else { return false }
            surfaceView.setChildExitedMessage(.init(v, threshold: config.abnormalCommandExitRuntime))
            return true
        default:
            return false
        }
    }

    static func progressReport(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_progress_report_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("progress report does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard let config = (NSApplication.shared.delegate as? AppDelegate)?.termi.config else { return }

            guard config.progressStyle else {
                Termi.logger.debug("progress_report action blocked by config")
                Task { @MainActor in
                    surfaceView.progressReport = nil
                }
                return
            }

            let progressReport = Termi.Action.ProgressReport(c: v)
            Task { @MainActor in
                if progressReport.state == .remove {
                    surfaceView.progressReport = nil
                } else {
                    surfaceView.progressReport = progressReport
                }
            }

        default:
            assertionFailure()
        }
    }
}
