import Foundation
import Testing
@testable import Termi

@Suite
struct TabActivityTests {
    private let home = "/Users/me"
    private let start = Date(timeIntervalSince1970: 1_000)

    private func finished(_ command: String?, exit: Int?, seconds: Double = 0.4) -> SurfaceCommandStatus {
        var status = SurfaceCommandStatus()
        status.start(at: start)
        if let command { status.noteTitle(command) }
        status.finish(exitCode: exit, duration: .milliseconds(Int(seconds * 1000)))
        return status
    }

    @Test func idleTabShowsNoMarkAndItsPath() {
        let activity = TabActivity(pwd: "/Users/me/Projects/termi")
        #expect(activity.mark == .none)
        #expect(activity.toolTip(home: home) == "~/Projects/termi")
    }

    @Test func idleTabWithoutPwdHasNoToolTip() {
        #expect(TabActivity().toolTip(home: home) == nil)
    }

    @Test func runningCommandShowsSpinnerAndElapsedTime() {
        var status = SurfaceCommandStatus()
        status.start(at: start)
        status.noteTitle("zig build test")
        let activity = TabActivity(status: status, bellPending: true, pwd: "/tmp")
        #expect(activity.mark == .running)
        #expect(activity.toolTip(now: start.addingTimeInterval(134), home: home) == "zig build test · running 2m 14s")
    }

    @Test func onlyTheFirstTitleAfterStartIsTheCommand() {
        var status = SurfaceCommandStatus()
        status.noteTitle("before")
        status.start(at: start)
        status.noteTitle("make deploy")
        status.noteTitle("vim: README")
        #expect(status.running?.command == "make deploy")
    }

    @Test func idleClaudeCodeStopsTheSpinner() {
        var status = finished("make", exit: 2)
        status.start(at: start)
        status.noteTitle("claude")
        status.noteTitle("✳ Claude Code")
        var activity = TabActivity(status: status, pwd: "/tmp")
        #expect(activity.mark == .none)
        #expect(activity.toolTip(home: home) == "claude · waiting for you")
        activity.bellPending = true
        #expect(activity.mark == .bell)

        status.noteTitle("◐ Fixing the tests")
        #expect(TabActivity(status: status).mark == .running)
        #expect(status.running?.command == "claude")
    }

    @Test func finishedAnswerLeavesADotUntilSeen() {
        var status = SurfaceCommandStatus()
        status.start(at: start)
        // Launching shows an idle title without any work before it.
        for title in ["claude", "Claude Code", "✳ Claude Code"] { status.noteTitle(title) }
        #expect(status.running?.finishedTurns == 0)
        for title in ["◐ Fix", "◑ Fix", "✳ Fix"] { status.noteTitle(title) }
        #expect(status.running?.finishedTurns == 1)

        var activity = TabActivity(status: status, donePending: true)
        #expect(activity.mark == .done)
        #expect(activity.toolTip(home: home) == "claude · finished, waiting for you")
        activity.bellPending = true
        #expect(activity.mark == .bell)
        activity.markSeen()
        #expect(activity.mark == .none)
    }

    @Test func editorsAndPagersDoNotSpin() {
        var status = SurfaceCommandStatus()
        status.start(at: start)
        status.noteTitle("ssh build-box")
        #expect(TabActivity(status: status).mark == .none)
        #expect(TabActivity(status: status).toolTip(home: home) == "ssh build-box · open")
        // Claude Code working on the other machine.
        status.noteTitle("◐ Fix")
        #expect(TabActivity(status: status).mark == .running)
    }

    @Test(arguments: [
        ("vim README.md", true), ("/usr/bin/less log", true), ("sudo -E nvim x", true),
        ("EDITOR=vi man git", true), ("python3", true), ("bash -l", true),
        ("python3 build.py", false), ("bash build.sh", false), ("bash -c 'make'", false),
        ("zig build test", false), ("vimrc-lint", false), ("", false),
    ])
    func interactivePrograms(commandLine: String, expected: Bool) {
        #expect(InteractivePrograms.contains(commandLine: commandLine) == expected)
    }

    @Test func ctrlCShowsNoFailedMark() {
        #expect(TabActivity(status: finished("sleep 9", exit: 130)).mark == .none)
    }

    @Test func bellBeatsFailedCommand() {
        let activity = TabActivity(status: finished("false", exit: 1), bellPending: true, pwd: "/Users/me/Downloads")
        #expect(activity.mark == .bell)
        #expect(activity.toolTip(home: home) == "~/Downloads · bell rang")
    }

    @Test func failedCommandShowsCrossAndExitCode() {
        let activity = TabActivity(status: finished("make deploy", exit: 2), pwd: "/tmp")
        #expect(activity.mark == .failed)
        #expect(activity.toolTip(home: home) == "make deploy · exited 2")
    }

    @Test func succeededOrUnknownExitShowsNoMark() {
        #expect(TabActivity(status: finished("ls", exit: 0)).mark == .none)
        #expect(TabActivity(status: finished("ls", exit: nil)).mark == .none)
    }

    @Test func newCommandClearsTheFailedMark() {
        var status = finished("make deploy", exit: 2)
        status.start(at: start)
        #expect(TabActivity(status: status).mark == .running)
        status.finish(exitCode: 0, duration: .seconds(1))
        #expect(TabActivity(status: status).mark == .none)
    }

    @Test func abbreviatesOnlyTheHomePrefix() {
        #expect(TabActivity.abbreviate("/Users/me", home: home) == "~")
        #expect(TabActivity.abbreviate("/Users/meta/x", home: home) == "/Users/meta/x")
        #expect(TabActivity.abbreviate("/opt", home: home) == "/opt")
    }

    @Test func durationFormats() {
        #expect(CommandDurationFormat.short(.milliseconds(400)) == "0.4s")
        #expect(CommandDurationFormat.short(.milliseconds(400), separator: " ") == "0.4 s")
        #expect(CommandDurationFormat.short(.seconds(42)) == "42s")
        #expect(CommandDurationFormat.short(.seconds(134)) == "2m 14s")
        #expect(CommandDurationFormat.short(.seconds(3_900)) == "1h 5m")
    }
}
