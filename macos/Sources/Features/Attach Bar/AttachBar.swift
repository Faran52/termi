import AppKit
import SwiftUI
import TermiKit

/// The slim bar under each terminal: an Attach button that puts file paths into
/// the prompt, then chips for the git branch, the last command and (debug builds)
/// DEBUG, and the update pill (focused pane only). Chips with nothing to show hide.
struct AttachBar: View {
    let surfaceView: Termi.SurfaceView

    /// The window's last focused pane; it keeps that role while Termi is in the background.
    @Environment(\.termiLastFocusedSurface) private var lastFocusedSurface

    @State private var repository: GitRepository?
    @State private var dirty: Bool?
    /// Branch switches made here; each one reads the repository again.
    @State private var switches = 0

    var body: some View {
        HStack(spacing: 6) {
            Button(action: attach) {
                Label("Attach", systemImage: "paperclip")
            }
            .buttonStyle(.borderless)
            .help("Insert file paths into the prompt")

            Spacer(minLength: 12)

            if let repository, let branch = AttachBarChips.branch(repository, dirty: dirty) {
                BranchChip(branch: branch, root: repository.root) { switches += 1 }
            }
            if let last = AttachBarChips.lastCommand(surfaceView.commandStatus.lastFinished) {
                LastCommandChip(last: last) { _ = surfaceView.surfaceModel?.perform(action: $0) }
            }
            if let tooltip = AttachBar.debugTooltip {
                DebugChip(tooltip: tooltip)
            }

            // Update status sits at the bar's trailing end, like a status bar's
            // notification area, so it never crowds the tabs or the title. Only the
            // window's last focused pane shows it, so a split window has one, and it
            // stays put while Termi is in the background.
            if lastFocusedSurface?.value === surfaceView, let appDelegate = NSApp.delegate as? AppDelegate {
                UpdatePill(model: appDelegate.updateViewModel)
            }
        }
        .labelStyle(AttachBar.CompactLabelStyle())
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(height: 26)
        .task(id: RefreshKey(pwd: surfaceView.pwd, lastFinished: surfaceView.commandStatus.lastFinished,
                             switches: switches)) {
            await refreshGitStatus()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Attach bar")
    }

    /// What restarts the git refresh: a new directory, a finished command or a switched branch.
    private struct RefreshKey: Equatable {
        var pwd: String?
        var lastFinished: SurfaceCommandStatus.Finished?
        var switches: Int
    }

    /// Reads the branch every 2 s (a file read, off the main actor) since branches
    /// change without a cd. The dirty check runs git, so it runs right away when the
    /// directory changes or a command finishes, and otherwise at most every 10 s.
    private func refreshGitStatus() async {
        var maxAge: Duration = .zero
        while !Task.isCancelled {
            let pwd = surfaceView.pwd
            let found = await Task.detached(priority: .utility) { pwd.flatMap(GitRepository.find(at:)) }.value
            guard !Task.isCancelled else { return }
            repository = found
            if let root = found?.root {
                let checked = await GitDirtyChecker.shared.isDirty(root: root, maxAge: maxAge)
                guard !Task.isCancelled else { return }
                dirty = checked
            } else {
                dirty = nil
            }
            maxAge = .seconds(10)
            try? await Task.sleep(for: .seconds(2))
        }
    }

    /// The DEBUG chip's tooltip, nil in release builds (no chip).
    static let debugTooltip: String? = AttachBarChips.debugTooltip(
        isDebug: Termi.info.mode == TERMI_BUILD_MODE_DEBUG,
        isReleaseSafe: Termi.info.mode == TERMI_BUILD_MODE_RELEASE_SAFE,
        bundleIdentifier: Bundle.main.bundleIdentifier)

    /// Lets the user pick files and folders, then pastes their shell-escaped
    /// paths into the prompt. Pasting (not typing) keeps paste protection.
    private func attach() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.prompt = "Attach"
        if let pwd = surfaceView.pwd {
            panel.directoryURL = URL(filePath: pwd, directoryHint: .isDirectory)
        }

        let surfaceView = self.surfaceView
        let insert: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            let text = panel.urls.map { Termi.Shell.escape($0.path) }.joined(separator: " ") + " "
            surfaceView.surfaceModel?.pasteText(text)
            Termi.moveFocus(to: surfaceView)
        }

        if let window = surfaceView.window {
            panel.beginSheetModal(for: window, completionHandler: insert)
        } else {
            insert(panel.runModal())
        }
    }

    /// Icon and title close together, as in the mockup.
    private struct CompactLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 4) {
                configuration.icon
                configuration.title
            }
        }
    }
}
