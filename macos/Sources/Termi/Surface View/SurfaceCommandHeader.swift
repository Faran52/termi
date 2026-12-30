import AppKit
import SwiftUI

/// The command whose output is at the top of the terminal while it is scrolled
/// up. Clicking it scrolls to where the command starts.
struct SurfaceCommandHeader: View {
    let command: String
    let surfaceView: Termi.SurfaceView

    var body: some View {
        Text(verbatim: command)
            .font(.system(size: 12, design: .monospaced))
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 8))
            .overlay { MouseArea(surfaceView: surfaceView, onClick: jump) }
            .padding(.horizontal, 6)
            .padding(.top, 4)
            .help("Scroll to this command")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Scroll to command: \(command)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { jump() }
    }

    /// The command is the nearest one above the first visible row.
    private func jump() {
        _ = surfaceView.surfaceModel?.perform(action: "jump_to_prompt:-1")
    }

    /// Takes clicks but hands scrolling to the terminal, which lies next to
    /// this view and not above it, so it would never get those events.
    private struct MouseArea: NSViewRepresentable {
        let surfaceView: Termi.SurfaceView
        let onClick: () -> Void

        func makeNSView(context: Context) -> CommandHeaderMouseView { CommandHeaderMouseView() }

        func updateNSView(_ view: CommandHeaderMouseView, context: Context) {
            view.scrollTarget = surfaceView
            view.onClick = onClick
        }
    }
}

final class CommandHeaderMouseView: NSView {
    weak var scrollTarget: NSView?
    var onClick: () -> Void = {}

    override func scrollWheel(with event: NSEvent) {
        scrollTarget?.scrollWheel(with: event)
    }

    // Not passed on, or the click would move the window or reach the terminal.
    override func mouseDown(with event: NSEvent) {}

    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() }
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }
}
