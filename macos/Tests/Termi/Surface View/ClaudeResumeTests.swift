import Foundation
import Testing
@testable import Termi

/// Tests for offering to go on with Claude Code after a restart.
struct ClaudeResumeTests {
    @Test func namesTheSessionByItsTitle() {
        #expect(ClaudeResume(title: "✳ Fix the tests", directory: "/x").name == "Fix the tests")
        #expect(ClaudeResume(title: "◐ Fix the tests", directory: "/x").name == "Fix the tests")
        #expect(ClaudeResume(title: "✳ Claude Code", directory: "/x").name == nil)
        #expect(ClaudeResume(title: "", directory: nil).name == nil)
    }

    @Test func letsTheUserPickAmongSeveralSessions() {
        #expect(ClaudeResume.command(sessionsInDirectory: 1) == "claude --continue")
        #expect(ClaudeResume.command(sessionsInDirectory: 2) == "claude --resume")
    }

    @Test(arguments: [
        (["claude"], true), (["/opt/bin/claude --model opus"], true), (["cc", "✳ Claude Code"], true),
        (["vim claude.md"], false), (["make", "Building"], false),
    ])
    func recognisesClaudeCode(_ titles: [String], _ expected: Bool) {
        var status = SurfaceCommandStatus()
        status.start()
        titles.forEach { status.noteTitle($0) }
        #expect(status.running?.isClaudeCode == expected)
        status.finish(exitCode: 0, duration: .seconds(1))
        #expect(status.running == nil)
    }
}
