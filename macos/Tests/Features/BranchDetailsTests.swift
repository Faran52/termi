import Foundation
import Testing
@testable import Termi

@Suite
struct BranchDetailsTests {
    @Test func readsGitStatus() {
        let status = " M src/a b.zig\0?? new.txt\0R  new name\0old name\0 D gone\0UU both\0A  added\0"
        let changes = BranchDetails.changes(fromStatus: status)
        #expect(changes.map(\.path) == ["src/a b.zig", "new.txt", "new name", "gone", "both", "added"])
        #expect(changes.map(\.kind) == [.modified, .untracked, .renamed, .deleted, .conflicted, .added])
        #expect(BranchDetails.changes(fromStatus: "").isEmpty)
    }

    @Test(.enabled(if: GitCommand.url != nil))
    func listsAndSwitchesBranches() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "termi-branches-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let identity = ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false"]
        _ = try await GitCommand.run(["init", "-q", "-b", "main"], root: root.path)
        _ = try await GitCommand.run(identity + ["commit", "-q", "--allow-empty", "-m", "one"], root: root.path)
        _ = try await GitCommand.run(["branch", "other"], root: root.path)
        try Data().write(to: root.appending(path: "file"))

        let details = try await BranchDetails.load(root: root.path)
        #expect(Set(details.branches) == ["main", "other"])
        #expect(details.changes == [.init(path: "file", kind: .untracked)])

        try await BranchDetails.switchBranch(to: "other", root: root.path)
        #expect(GitRepository.find(at: root.path)?.branch == "other")
        await #expect(throws: GitCommand.Failure.self) {
            try await BranchDetails.switchBranch(to: "missing", root: root.path)
        }
    }
}
