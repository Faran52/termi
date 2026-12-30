import Foundation

/// The mark shown at a tab's right end.
enum TabActivityMark: Equatable, Sendable {
    case none
    /// A command is running.
    case running
    /// The bell rang while the tab wasn't selected.
    case bell
    /// Claude Code finished its answer while the tab wasn't selected.
    case done
    /// The last command exited non-zero.
    case failed
}

/// What a tab shows about its focused pane: the mark at its right end and its
/// tooltip. Built from shell-integration state; pure so it can be tested.
struct TabActivity: Equatable, Sendable {
    var status = SurfaceCommandStatus()
    /// The bell rang while the tab wasn't selected; cleared when it is selected.
    var bellPending = false
    /// A program went from working to waiting while the tab wasn't selected; cleared when
    /// it is selected or the program works again.
    var donePending = false
    var pwd: String?

    /// Running beats the bell, the bell beats a finished answer, that beats a failed command.
    /// A program that waits for the user (an idle Claude Code, vim) has no spinner.
    var mark: TabActivityMark {
        if status.running?.isWorking == true { return .running }
        if bellPending { return .bell }
        if donePending { return .done }
        if status.running != nil { return .none }
        if status.lastFinished?.failed == true { return .failed }
        return .none
    }

    /// The user looked at the tab.
    mutating func markSeen() {
        bellPending = false
        donePending = false
    }

    /// "~/Projects/termi", "zig build test · running 2m 14s",
    /// "~/Downloads · bell rang" or "make deploy · exited 2".
    func toolTip(now: Date = .now, home: String = NSHomeDirectory()) -> String? {
        let path = pwd.map { Self.abbreviate($0, home: home) }
        switch mark {
        case .running:
            let elapsed = max(0, now.timeIntervalSince(status.running?.startedAt ?? now))
            let time = CommandDurationFormat.short(.milliseconds(Int(elapsed * 1000)))
            return "\(status.running?.command ?? path ?? "Command") · running \(time)"
        case .bell:
            return "\(path ?? "Terminal") · bell rang"
        case .done:
            return "\(status.running?.command ?? path ?? "Command") · finished, waiting for you"
        case .failed:
            let code = status.lastFinished?.exitCode ?? 1
            return "\(status.lastFinished?.command ?? path ?? "Command") · exited \(code)"
        case .none:
            guard let running = status.running else { return path }
            return "\(running.command ?? path ?? "Command") · \(running.isWaiting ? "waiting for you" : "open")"
        }
    }

    /// Replaces the home directory prefix with "~".
    static func abbreviate(_ path: String, home: String) -> String {
        guard !home.isEmpty else { return path }
        if path == home { return "~" }
        let prefix = home.hasSuffix("/") ? home : home + "/"
        guard path.hasPrefix(prefix) else { return path }
        return "~/" + path.dropFirst(prefix.count)
    }
}
