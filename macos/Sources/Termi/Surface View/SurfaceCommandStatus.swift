import Foundation

/// The shell-integration state of the commands run in one surface: whether a
/// command is running now and how the last one ended. Fed by the core's
/// `command_started` and `command_finished` actions (OSC 133;C and 133;D).
struct SurfaceCommandStatus: Equatable, Sendable {
    /// A command that is running now.
    struct Running: Equatable, Sendable {
        /// The command line, taken from the title the shell sets right after
        /// the command starts. Nil when the shell doesn't set titles.
        var command: String?
        var startedAt: Date
        /// What the program last said about itself in its title.
        var report: Report?
        /// How often the program went from working to waiting, such as Claude Code
        /// finishing its answer.
        var finishedTurns = 0

        /// Claude Code starts its title with ✳ while idle and with a turning ◐ ◑ while it works.
        enum Report: Equatable, Sendable {
            case working
            case waiting

            init?(title: String) {
                switch title.first {
                case "✳": self = .waiting
                case "◐", "◑", "◒", "◓": self = .working
                default: return nil
                }
            }
        }

        /// The program has nothing to do until the user acts.
        var isWaiting: Bool { report == .waiting }
        /// An editor, pager or shell on another machine: open until the user leaves it,
        /// so its running time says nothing. Its title can still say that it works.
        var isInteractive: Bool {
            report != .working && command.map(InteractivePrograms.contains(commandLine:)) == true
        }
        /// Claude Code, by name or by the mark in its title, which also shows behind an alias.
        var isClaudeCode: Bool {
            report != nil || command?.split(separator: " ").first?.split(separator: "/").last == "claude"
        }
        /// Busy with something the user may be waiting for.
        var isWorking: Bool { !isWaiting && !isInteractive }
    }

    /// The last command that finished.
    struct Finished: Equatable, Sendable {
        var command: String?
        /// Nil when the shell didn't report an exit code.
        var exitCode: Int?
        var duration: Duration

        var succeeded: Bool { exitCode == 0 }
        /// Ctrl+C ended it (128 + SIGINT); the user stopped it, so it isn't a failure.
        var interrupted: Bool { exitCode == 130 }
        var failed: Bool { (exitCode ?? 0) != 0 && !interrupted }
    }

    private(set) var running: Running?
    private(set) var lastFinished: Finished?

    /// True while a command runs whose command line isn't known yet.
    var wantsCommandTitle: Bool { running != nil && running?.command == nil }

    mutating func start(at date: Date = .now) {
        running = Running(command: nil, startedAt: date)
    }

    /// Records the first title after the start as the running command's command line
    /// (the shell sets it), and reads from the later ones whether the program waits.
    mutating func noteTitle(_ title: String) {
        guard running != nil, !title.isEmpty else { return }
        if wantsCommandTitle {
            running?.command = title
        } else {
            let report = Running.Report(title: title)
            if running?.report == .working, report == .waiting { running?.finishedTurns += 1 }
            running?.report = report
        }
    }

    mutating func finish(exitCode: Int?, duration: Duration) {
        lastFinished = Finished(command: running?.command, exitCode: exitCode, duration: duration)
        running = nil
    }
}

/// Short durations for command status: "0.4s", "12s", "2m 14s", "1h 5m".
enum CommandDurationFormat {
    /// The compact form; `separator` goes between a number and its unit
    /// ("0.4s" in a chip, "0.4 s" in a sentence).
    static func short(_ duration: Duration, separator: String = "") -> String {
        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        if seconds < 10 {
            let tenths = (seconds * 10).rounded() / 10
            return tenths.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US_POSIX")))
                + "\(separator)s"
        }

        let whole = Int(seconds.rounded(.down))
        if whole < 60 { return "\(whole)\(separator)s" }
        if whole < 3600 { return "\(whole / 60)\(separator)m \(whole % 60)\(separator)s" }
        return "\(whole / 3600)\(separator)h \(whole % 3600 / 60)\(separator)m"
    }
}
