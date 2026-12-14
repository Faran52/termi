import AppKit
import SwiftUI

/// The slim bar under each terminal: an Attach button that puts file paths into
/// the prompt, and on the right the working directory, git branch and the update
/// pill (focused pane only).
struct AttachBar: View {
    let surfaceView: Termi.SurfaceView

    /// The window's last focused pane; it keeps that role while Termi is in the background.
    @Environment(\.termiLastFocusedSurface) private var lastFocusedSurface

    @State private var branch: String?

    var body: some View {
        HStack(spacing: 10) {
            Button(action: attach) {
                Label("Attach", systemImage: "paperclip")
            }
            .buttonStyle(.borderless)
            .help("Insert file paths into the prompt")

            Spacer(minLength: 12)

            if let pwd = surfaceView.pwd {
                Label(AttachBar.abbreviated(pwd), systemImage: "folder")
                    .lineLimit(1)
                    .truncationMode(.head)
                    .help(pwd)
            }
            if let branch {
                Label(branch, systemImage: "arrow.triangle.branch")
                    .lineLimit(1)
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
        .padding(.horizontal, 10)
        .frame(height: 26)
        .task(id: surfaceView.pwd) {
            // Branches change without a cd (git switch), so keep checking.
            while !Task.isCancelled {
                branch = surfaceView.pwd.flatMap(AttachBar.gitBranch(at:))
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Attach bar")
    }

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

    /// The path with the home directory shown as ~.
    static func abbreviated(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        return path
    }

    /// The current git branch for a directory (or the short commit when HEAD is
    /// detached), read from .git/HEAD without running git. Nil outside a repo.
    static func gitBranch(at path: String) -> String? {
        let fileManager = FileManager.default
        var directory = URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL
        while true {
            let dotGit = directory.appending(path: ".git")
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) {
                var gitDir = dotGit
                if !isDirectory.boolValue {
                    // Worktrees and submodules: ".git" is a file with "gitdir: <path>".
                    guard let contents = try? String(contentsOf: dotGit, encoding: .utf8),
                          let line = contents.split(separator: "\n").first,
                          line.hasPrefix("gitdir: ") else { return nil }
                    let target = String(line.dropFirst("gitdir: ".count))
                    gitDir = target.hasPrefix("/")
                        ? URL(filePath: target, directoryHint: .isDirectory)
                        : directory.appending(path: target, directoryHint: .isDirectory)
                }
                guard let head = try? String(contentsOf: gitDir.appending(path: "HEAD"), encoding: .utf8)
                else { return nil }
                let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasPrefix("ref: refs/heads/") {
                    return String(trimmed.dropFirst("ref: refs/heads/".count))
                }
                return trimmed.isEmpty ? nil : String(trimmed.prefix(7))
            }
            let parent = directory.deletingLastPathComponent()
            if parent.path == directory.path { return nil }
            directory = parent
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
