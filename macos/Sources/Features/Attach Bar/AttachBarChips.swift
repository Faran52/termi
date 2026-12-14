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

    /// "✓ 0.4s" or "✗ exit 2" for the last finished command; nil before the first.
    static func lastCommand(_ finished: SurfaceCommandStatus.Finished?) -> LastCommand? {
        guard let finished else { return nil }
        let short = CommandDurationFormat.short(finished.duration)
        let spaced = CommandDurationFormat.short(finished.duration, separator: " ")
        // The command line, when the shell reported it, goes on a second line.
        let commandLine = finished.command.map { "\n\($0)" } ?? ""
        if let code = finished.exitCode, code != 0 {
            return LastCommand(
                text: "✗ exit \(code)",
                failed: true,
                tooltip: "Last command failed with exit code \(code) after \(spaced)\(commandLine)")
        }
        if finished.exitCode == nil {
            return LastCommand(text: short, failed: false, tooltip: "Last command finished in \(spaced)\(commandLine)")
        }
        return LastCommand(text: "✓ \(short)", failed: false, tooltip: "Last command succeeded in \(spaced)\(commandLine)")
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
