import AppKit

extension TerminalController {
    /// Feeds the tab's mark and tooltip from the focused (or last focused) pane:
    /// its command status and pwd, plus the window's bell.
    func observeTabActivity() {
        tabActivityTask?.cancel()
        tabActivityTask = nil

        guard let surface = focusedSurface else { return }
        tabActivityTask = Task { @MainActor [weak self, weak surface] in
            let values = Observations {
                (surface?.commandStatus ?? SurfaceCommandStatus(), surface?.pwd, self?.bell ?? false)
            }
            var lastBell = false
            var lastPwd: String?
            var lastTurns = surface?.commandStatus.running?.finishedTurns ?? 0
            for await (status, pwd, bell) in values {
                guard let self, let window = self.window as? TerminalWindow else { return }
                var activity = window.tabActivity
                activity.status = status
                activity.pwd = pwd

                // A bell that rings while another tab is selected leaves a dot
                // until this tab is selected again (bell-features `title`).
                if !bell || !self.termi.config.bellFeatures.contains(.title) {
                    activity.bellPending = false
                } else if !lastBell && !self.isSelectedTab {
                    activity.bellPending = true
                }
                lastBell = bell

                // Claude Code finishing its answer leaves a dot in the same way.
                let turns = status.running?.finishedTurns ?? 0
                if turns > lastTurns {
                    activity.donePending = !self.isSelectedTab
                } else if status.running?.isWorking != false {
                    activity.donePending = false
                }
                lastTurns = turns
                window.tabActivity = activity

                if let pwd, pwd != lastPwd {
                    lastPwd = pwd
                    let mode = self.termi.config.tabColorByProject
                    let project = await Task.detached { ProjectTabColors.project(of: pwd) }.value
                    window.applyProjectTabColor(ProjectTabColors().color(for: project, mode: mode))
                }
            }
        }
    }

    /// Whether this window is the tab its tab group shows (true when it has no tabs).
    private var isSelectedTab: Bool {
        guard let window, let group = window.tabGroup, group.windows.count > 1 else { return true }
        return group.selectedWindow === window
    }
}
