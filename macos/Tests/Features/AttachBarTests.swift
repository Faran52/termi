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
            #expect(GitRepository.find(at: sub.path) == GitRepository(root: root.standardizedFileURL.path, branch: "feature/viewer"))
        }
    }

    @Test func detachedHeadShowsShortCommit() throws {
        try withTemporaryDirectory { root in
            try write("0123456789abcdef0123456789abcdef01234567\n", to: root.appending(path: ".git/HEAD"))
            #expect(GitRepository.find(at: root.path)?.branch == "0123456")
        }
    }

    @Test func worktreeGitFile() throws {
        try withTemporaryDirectory { root in
            let gitDir = root.appending(path: "main/.git/worktrees/wt", directoryHint: .isDirectory)
            try write("ref: refs/heads/wt-branch\n", to: gitDir.appending(path: "HEAD"))
            let worktree = root.appending(path: "wt", directoryHint: .isDirectory)
            try write("gitdir: \(gitDir.path)\n", to: worktree.appending(path: ".git"))
            #expect(GitRepository.find(at: worktree.path)?.branch == "wt-branch")
        }
    }

    @Test func noRepository() throws {
        try withTemporaryDirectory { root in
            #expect(GitRepository.find(at: root.path) == nil)
        }
    }

    // MARK: Chips

    @Test func branchChipHiddenOutsideRepository() {
        #expect(AttachBarChips.branch(nil, dirty: nil) == nil)
        #expect(AttachBarChips.branch(GitRepository(root: "/r", branch: nil), dirty: true) == nil)
    }

    @Test func branchChipDirtyDotAndTooltip() {
        let repository = GitRepository(root: "/r", branch: "termi")
        let dirty = AttachBarChips.branch(repository, dirty: true)
        #expect(dirty == .init(name: "termi", dirty: true, tooltip: "Branch termi · uncommitted changes"))
        let clean = AttachBarChips.branch(repository, dirty: false)
        #expect(clean == .init(name: "termi", dirty: false, tooltip: "Branch termi · no uncommitted changes"))
        let unknown = AttachBarChips.branch(repository, dirty: nil)
        #expect(unknown == .init(name: "termi", dirty: false, tooltip: "Branch termi"))
    }

    private func finished(exit: Int?, milliseconds: Int, command: String? = nil) -> SurfaceCommandStatus.Finished {
        var status = SurfaceCommandStatus()
        status.start()
        if let command { status.noteTitle(command) }
        status.finish(exitCode: exit, duration: .milliseconds(milliseconds))
        return status.lastFinished!
    }

    @Test func lastCommandChipHiddenBeforeFirstCommand() {
        #expect(AttachBarChips.lastCommand(nil) == nil)
    }

    @Test func lastCommandSucceeded() {
        let chip = AttachBarChips.lastCommand(finished(exit: 0, milliseconds: 400))
        #expect(chip == .init(text: "✓ 0.4s", failed: false, tooltip: "Last command succeeded in 0.4 s"))
    }

    @Test func lastCommandFailedShowsExitCode() {
        let chip = AttachBarChips.lastCommand(finished(exit: 2, milliseconds: 3_000, command: "zig build test"))
        #expect(chip?.text == "✗ zig build test · exit 2")
        #expect(chip?.failed == true)
        #expect(chip?.tooltip == "Last command failed with exit code 2 after 3.0 s\nzig build test")
    }

    @Test func ctrlCIsNotAFailure() {
        let chip = AttachBarChips.lastCommand(finished(exit: 130, milliseconds: 400, command: "sleep 9"))
        #expect(chip?.text == "stopped")
        #expect(chip?.failed == false)
    }

    @Test func commonExitCodesAreExplained() {
        let chip = AttachBarChips.lastCommand(finished(exit: 127, milliseconds: 100, command: "gti status"))
        #expect(chip?.explanation?.hasPrefix("Command not found") == true)
        #expect(chip?.tooltip.contains("Command not found") == true)
        #expect(AttachBarChips.explanation(ofExitCode: 1) == nil)
    }

    @Test func longCommandsAreCutInTheChip() {
        #expect(AttachBarChips.shortName("make\ndeploy") == "make")
        let long = AttachBarChips.shortName(String(repeating: "x", count: 60))
        #expect(long.count == 28 && long.hasSuffix("…"))
    }

    @Test func lastCommandWithoutExitCode() {
        let chip = AttachBarChips.lastCommand(finished(exit: nil, milliseconds: 134_000))
        #expect(chip == .init(text: "2m 14s", failed: false, tooltip: "Last command finished in 2 m 14 s"))
    }

    @Test func debugChipOnlyInDebugBuilds() {
        #expect(AttachBarChips.debugTooltip(isDebug: false, isReleaseSafe: false, bundleIdentifier: "x") == nil)
        let debug = AttachBarChips.debugTooltip(isDebug: true, isReleaseSafe: false, bundleIdentifier: "com.faran52.termi.debug")
        #expect(debug?.hasPrefix("Debug build · com.faran52.termi.debug") == true)
        let safe = AttachBarChips.debugTooltip(isDebug: false, isReleaseSafe: true, bundleIdentifier: nil)
        #expect(safe?.hasPrefix("Release-safe build.") == true)
    }

    @Test func dirtyCheckSeesUntrackedFiles() async throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "AttachBarTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let git = Process()
        git.executableURL = URL(filePath: "/usr/bin/git")
        git.arguments = ["init", "-q", root.path]
        try git.run()
        git.waitUntilExit()
        let checker = GitDirtyChecker()
        #expect(await checker.isDirty(root: root.path, maxAge: .zero) == false)
        try write("x", to: root.appending(path: "new.txt"))
        #expect(await checker.isDirty(root: root.path, maxAge: .seconds(60)) == false, "cached")
        #expect(await checker.isDirty(root: root.path, maxAge: .zero) == true)
    }
}
