import SwiftUI

/// The offer to go on with the Claude Code session a pane had before a restart.
struct ClaudeResume: Equatable, Sendable {
    /// The pane's title back then without Claude Code's mark, which names the session.
    let name: String?
    let directory: String?
    /// False once the user answered or ran something else.
    var isOffered = true

    init(title: String, directory: String?) {
        let name = title.drop { "✳◐◑◒◓ ".contains($0) }
        self.name = name.isEmpty || name == "Claude Code" ? nil : String(name)
        self.directory = directory
    }

    /// Claude Code finds a session by folder. It can go on with the last one by itself, but
    /// if several panes had one there, only the user can tell which is which.
    static func command(sessionsInDirectory count: Int) -> String {
        count > 1 ? "claude --resume" : "claude --continue"
    }
}

extension Termi.SurfaceView {
    /// Whether to offer going on with Claude Code after the next restart: it runs now, or
    /// the last offer is still open.
    var hadClaudeCode: Bool {
        commandStatus.running?.isClaudeCode == true || claudeResume?.isOffered == true
    }

    func resumeClaude() {
        guard let directory = claudeResume?.directory else { return }
        let sessions = TerminalController.all
            .flatMap { controller in controller.surfaceTree.map { $0 } }
            .filter { $0.claudeResume?.directory == directory }
        dismissClaudeResume()
        let command = ClaudeResume.command(sessionsInDirectory: sessions.count)
        _ = surfaceModel?.perform(action: "text:\(command)\\r")
        Termi.moveFocus(to: self)
    }

    func dismissClaudeResume() {
        guard claudeResume?.isOffered == true else { return }
        claudeResume?.isOffered = false
        window?.invalidateRestorableState()
    }
}

/// The question at the bottom of a restored pane.
struct ClaudeResumeBar: View {
    let surfaceView: Termi.SurfaceView

    var body: some View {
        if let resume = surfaceView.claudeResume, resume.isOffered {
            HStack(spacing: 8) {
                Text(resume.name.map { "Continue \u{201C}\($0)\u{201D}?" } ?? "Continue with Claude Code?")
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help("Claude Code was open here before Termi restarted")
                Spacer(minLength: 12)
                Button("Not Now") {
                    surfaceView.dismissClaudeResume()
                    Termi.moveFocus(to: surfaceView)
                }
                Button("Continue") { surfaceView.resumeClaude() }
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.small)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.regularMaterial)
            .accessibilityElement(children: .contain)
        }
    }
}
