import Foundation
import Testing
@testable import Termi

struct AttachBarTests {
    /// A fresh temporary directory, removed when the test ends.
    private func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "AttachBarTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(root)
    }

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    @Test func branchFromSubdirectory() throws {
        try withTemporaryDirectory { root in
            try write("ref: refs/heads/feature/viewer\n", to: root.appending(path: ".git/HEAD"))
            let sub = root.appending(path: "a/b", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
            #expect(AttachBar.gitBranch(at: sub.path) == "feature/viewer")
        }
    }

    @Test func detachedHeadShowsShortCommit() throws {
        try withTemporaryDirectory { root in
            try write("0123456789abcdef0123456789abcdef01234567\n", to: root.appending(path: ".git/HEAD"))
            #expect(AttachBar.gitBranch(at: root.path) == "0123456")
        }
    }

    @Test func worktreeGitFile() throws {
        try withTemporaryDirectory { root in
            let gitDir = root.appending(path: "main/.git/worktrees/wt", directoryHint: .isDirectory)
            try write("ref: refs/heads/wt-branch\n", to: gitDir.appending(path: "HEAD"))
            let worktree = root.appending(path: "wt", directoryHint: .isDirectory)
            try write("gitdir: \(gitDir.path)\n", to: worktree.appending(path: ".git"))
            #expect(AttachBar.gitBranch(at: worktree.path) == "wt-branch")
        }
    }

    @Test func noRepository() throws {
        try withTemporaryDirectory { root in
            #expect(AttachBar.gitBranch(at: root.path) == nil)
        }
    }

    @Test func abbreviatesHome() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        #expect(AttachBar.abbreviated(home) == "~")
        #expect(AttachBar.abbreviated(home + "/Projects") == "~/Projects")
        #expect(AttachBar.abbreviated("/tmp") == "/tmp")
        #expect(AttachBar.abbreviated(home + "x") == home + "x")
    }
}
