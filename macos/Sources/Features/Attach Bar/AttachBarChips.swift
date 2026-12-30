import Foundation

/// What the attach bar's chips show and say, kept apart from the view so it
/// can be tested. A chip that has nothing to show is nil.
enum AttachBarChips {
    /// The git branch chip.
    struct Branch: Equatable {
        var name: String
        /// Shows the amber dot.
        var dirty: Bool
        var tooltip: String
    }

    /// The last finished command's chip.
    struct LastCommand: Equatable {
        var text: String
        var failed: Bool
        var tooltip: String
        /// What the exit code means, when it has a common meaning.
        var explanation: String?
    }

    /// The branch chip for a repository; nil outside one or when HEAD can't be read.
    /// `dirty` is nil while unknown (no git to ask, or the check gave up).
    static func branch(_ repository: GitRepository?, dirty: Bool?) -> Branch? {
        guard let name = repository?.branch, !name.isEmpty else { return nil }
        let state = switch dirty {
        case true: " · uncommitted changes"
        case false: " · no uncommitted changes"
        case nil: ""
        }
        return Branch(name: name, dirty: dirty == true, tooltip: "Branch \(name)\(state)")
    }

    /// "✓ 0.4s", "✗ make deploy · exit 2" or "stopped" for the last finished command; nil before the first.
    static func lastCommand(_ finished: SurfaceCommandStatus.Finished?) -> LastCommand? {
        guard let finished else { return nil }
        let short = CommandDurationFormat.short(finished.duration)
        let spaced = CommandDurationFormat.short(finished.duration, separator: " ")
        // The command line, when the shell reported it, goes on a second line.
        let commandLine = finished.command.map { "\n\($0)" } ?? ""
        if finished.interrupted {
            return LastCommand(
                text: "stopped", failed: false,
                tooltip: "Last command stopped with Ctrl+C after \(spaced)\(commandLine)")
        }
        if let code = finished.exitCode, code != 0 {
            let name = finished.command.map { "\(shortName($0)) · " } ?? ""
            let explanation = explanation(ofExitCode: code)
            return LastCommand(
                text: "✗ \(name)exit \(code)",
                failed: true,
                tooltip: "Last command failed with exit code \(code) after \(spaced)"
                    + (explanation.map { "\n\($0)" } ?? "") + commandLine,
                explanation: explanation)
        }
        if finished.exitCode == nil {
            return LastCommand(text: short, failed: false, tooltip: "Last command finished in \(spaced)\(commandLine)")
        }
        return LastCommand(text: "✓ \(short)", failed: false, tooltip: "Last command succeeded in \(spaced)\(commandLine)")
    }

    /// The command's first line, cut to fit the chip.
    static func shortName(_ command: String, limit: Int = 28) -> String {
        let line = command.split(whereSeparator: \.isNewline).first.map(String.init) ?? command
        return line.count > limit ? line.prefix(limit - 1).trimmingCharacters(in: .whitespaces) + "…" : line
    }

    /// The shell's own meaning for an exit code; nil when only the program knows.
    static func explanation(ofExitCode code: Int) -> String? {
        switch code {
        case 126: "The file was found but couldn't be run. Check its permissions."
        case 127: "Command not found. Check the spelling, or whether it is installed."
        case 129: "The terminal closed while it was running (SIGHUP)."
        case 134: "It crashed or aborted itself (SIGABRT)."
        case 137: "It was killed (SIGKILL), by you or by macOS, for example when memory ran out."
        case 138, 139: "It crashed on a bad memory access."
        case 141: "The program reading its output closed early (SIGPIPE). Usually harmless."
        case 143: "It was asked to quit (SIGTERM)."
        default: nil
        }
    }

    /// The DEBUG chip's tooltip for a debug or release-safe build; nil for
    /// release builds, which show no chip.
    static func debugTooltip(isDebug: Bool, isReleaseSafe: Bool, bundleIdentifier: String?) -> String? {
        let kind: String
        if isDebug {
            kind = "Debug build"
        } else if isReleaseSafe {
            kind = "Release-safe build"
        } else {
            return nil
        }
        let suffix = bundleIdentifier.map { " · \($0)" } ?? ""
        return "\(kind)\(suffix). Performance is slower than a release build."
    }
}
