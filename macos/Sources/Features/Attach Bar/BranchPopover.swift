import AppKit
import SwiftUI

/// What the branch chip opens: the changed files, and the local branches to switch to.
struct BranchPopover: View {
    let root: String
    let current: String
    /// Called after switching, so the bar reads the branch again.
    let onSwitch: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var details: BranchDetails?
    @State private var problem: String?
    @State private var query = ""
    @State private var switching: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let details {
                changes(details.changes)
                Divider()
                branches(details.branches)
            } else if problem == nil {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.callout)
        .foregroundStyle(.primary)
        .padding(12)
        .frame(width: 320)
        .task { await load() }
    }

    @ViewBuilder private func changes(_ changes: [BranchDetails.Change]) -> some View {
        heading(changes.isEmpty ? "No changes" : changes.count == 1 ? "1 changed file" : "\(changes.count) changed files")
        if !changes.isEmpty {
            list(rows: changes.count) {
                ForEach(changes) { change in
                    BranchPopoverRow(help: "\(change.kind.name). Click to show it in Finder.") {
                        reveal(change)
                    } label: {
                        Text(change.kind.rawValue)
                            .font(.caption.monospaced().bold())
                            .foregroundStyle(change.kind == .conflicted || change.kind == .deleted ? .red : .secondary)
                            .frame(width: 12)
                            .accessibilityLabel(change.kind.name)
                        Text(change.path).lineLimit(1).truncationMode(.head)
                    }
                }
            }
        }
    }

    @ViewBuilder private func branches(_ branches: [String]) -> some View {
        let shown = branches.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
        heading("Switch branch")
        if branches.count > 8 {
            TextField("Find a branch", text: $query)
                .textFieldStyle(.roundedBorder)
        }
        list(rows: shown.count) {
            ForEach(shown, id: \.self) { branch in
                BranchPopoverRow(help: branch == current ? "The current branch" : "Switch to \(branch)") {
                    Task { await change(to: branch) }
                } label: {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .opacity(branch == current ? 1 : 0)
                        .frame(width: 12)
                    Text(branch).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    if switching == branch { ProgressView().controlSize(.mini) }
                }
                .disabled(switching != nil || branch == current)
            }
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    }

    /// Up to seven rows, then it scrolls.
    private func list(rows: Int, @ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, content: content)
        }
        .frame(height: CGFloat(min(rows, 7)) * BranchPopoverRow<EmptyView>.height)
    }

    private func load() async {
        do {
            details = try await BranchDetails.load(root: root)
        } catch {
            problem = error.localizedDescription
        }
    }

    private func change(to branch: String) async {
        switching = branch
        problem = nil
        do {
            try await BranchDetails.switchBranch(to: branch, root: root)
            onSwitch()
            dismiss()
        } catch {
            problem = error.localizedDescription
        }
        switching = nil
    }

    private func reveal(_ change: BranchDetails.Change) {
        let file = URL(filePath: root, directoryHint: .isDirectory).appending(path: change.path)
        // A deleted file is gone; show the folder it was in.
        NSWorkspace.shared.activateFileViewerSelecting(
            [FileManager.default.fileExists(atPath: file.path) ? file : file.deletingLastPathComponent()])
    }
}

/// A row that highlights under the pointer, like a menu item.
private struct BranchPopoverRow<Label: View>: View {
    static var height: CGFloat { 24 }

    let help: String
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var hovered = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8, content: label)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height, alignment: .leading)
                .background(hovered && isEnabled ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear),
                            in: .rect(cornerRadius: 5))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(help)
    }
}
