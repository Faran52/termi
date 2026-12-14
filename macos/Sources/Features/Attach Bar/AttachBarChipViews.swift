import SwiftUI

/// The amber used for the dirty dot and the DEBUG chip, as in the mockup.
private let attachBarAmber = Color(red: 0.82, green: 0.6, blue: 0.13)

/// The git branch: a branch icon, the name and an amber dot for uncommitted changes.
struct BranchChip: View {
    let branch: AttachBarChips.Branch

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.triangle.branch")
                .imageScale(.small)
            Text(branch.name)
                .lineLimit(1)
                .truncationMode(.middle)
            if branch.dirty {
                Circle()
                    .fill(attachBarAmber)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(.primary.opacity(0.05), in: Capsule())
        .help(branch.tooltip)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(branch.tooltip)
    }
}

/// How the last command ended: quiet when it succeeded, red when it failed.
struct LastCommandChip: View {
    let last: AttachBarChips.LastCommand

    var body: some View {
        Text(last.text)
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(last.failed ? AnyShapeStyle(Color(nsColor: .systemRed)) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(last.failed ? Color(nsColor: .systemRed).opacity(0.08) : .clear, in: Capsule())
            .help(last.tooltip)
            .accessibilityLabel(last.tooltip)
    }
}

/// A small amber DEBUG tag; it replaces the full-width debug build banner.
struct DebugChip: View {
    let tooltip: String

    var body: some View {
        Text("DEBUG")
            .font(.system(size: 9.5, weight: .semibold))
            .tracking(0.5)
            .foregroundStyle(attachBarAmber)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(attachBarAmber.opacity(0.1), in: RoundedRectangle(cornerRadius: 5))
            .overlay {
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(attachBarAmber.opacity(0.33), lineWidth: 0.5)
            }
            .help(tooltip)
            .accessibilityLabel(tooltip)
    }
}
