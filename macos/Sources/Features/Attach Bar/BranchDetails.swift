import Foundation

/// A repository's branches and changed files, for the branch chip's popover.
struct BranchDetails: Equatable, Sendable {
    /// Local branches, the most recently committed first.
    var branches: [String]
    var changes: [Change]

    /// A file that differs from the last commit.
    struct Change: Equatable, Identifiable, Sendable {
        var path: String
        var kind: Kind
        var id: String { path }

        enum Kind: String, Sendable {
            case added = "A"
            case modified = "M"
            case deleted = "D"
            case renamed = "R"
            case conflicted = "!"
            case untracked = "?"

            var name: String {
                switch self {
                case .added: "Added"
                case .modified: "Modified"
                case .deleted: "Deleted"
                case .renamed: "Renamed"
                case .conflicted: "Has conflicts"
                case .untracked: "New, not added to git"
                }
            }
        }
    }

    static func load(root: String) async throws -> BranchDetails {
        async let branches = GitCommand.run(
            ["for-each-ref", "--sort=-committerdate", "--count=200", "--format=%(refname:short)", "refs/heads"],
            root: root)
        async let status = GitCommand.run(
            ["--no-optional-locks", "status", "--porcelain=v1", "-z", "--untracked-files=normal"], root: root)
        return try await BranchDetails(
            branches: branches.split(separator: "\n").map(String.init),
            changes: changes(fromStatus: status))
    }

    /// Switches the work tree to a local branch. Git refuses when that would lose changes.
    static func switchBranch(to branch: String, root: String) async throws {
        _ = try await GitCommand.run(["switch", "--no-guess", branch], root: root, timeout: .seconds(60))
    }

    /// Reads `git status --porcelain=v1 -z`: "XY path", and after a rename the old path.
    static func changes(fromStatus status: String) -> [Change] {
        var fields = status.split(separator: "\0", omittingEmptySubsequences: true)[...]
        var changes: [Change] = []
        while let field = fields.popFirst() {
            guard field.count > 3 else { continue }
            let code = field.prefix(2)
            if code.contains("R") || code.contains("C") { _ = fields.popFirst() }
            changes.append(Change(path: String(field.dropFirst(3)), kind: kind(of: String(code))))
        }
        return changes
    }

    private static func kind(of code: String) -> Change.Kind {
        switch code {
        case "??": .untracked
        case "DD", "AU", "UD", "UA", "DU", "AA", "UU": .conflicted
        case _ where code.contains("R"): .renamed
        case _ where code.contains("D"): .deleted
        case _ where code.contains("A") || code.contains("C"): .added
        default: .modified
        }
    }
}
