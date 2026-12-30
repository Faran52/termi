import SwiftUI

/// The activity mark at a tab's right end: a blue spinner while a command
/// runs, an amber dot when the bell rang, a red ✗ when the last command failed.
struct TabActivityMarkView: View {
    let mark: TabActivityMark

    var body: some View {
        Group {
            switch mark {
            case .running:
                TabActivitySpinner()
            case .bell:
                Circle()
                    .fill(Color(red: 0.82, green: 0.60, blue: 0.13))
                    .frame(width: 6, height: 6)
            case .done:
                Circle()
                    .fill(Color(nsColor: .systemGreen))
                    .frame(width: 6, height: 6)
                    .accessibilityLabel("Finished")
            case .failed:
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Color(nsColor: .systemRed))
            case .none:
                Color.clear
            }
        }
        .frame(width: mark == .none ? 0 : 10, height: 10)
    }
}

/// A 9pt blue ring with a brighter quarter arc that turns once a second.
/// Drawn by hand because macOS's own spinner ignores tint.
private struct TabActivitySpinner: View {
    private static let blue = Color(red: 0x58 / 255, green: 0xA6 / 255, blue: 0xFF / 255)

    var body: some View {
        TimelineView(.animation) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
            ZStack {
                Circle()
                    .stroke(Self.blue.opacity(0.27), lineWidth: 1.5)
                Circle()
                    .trim(from: 0, to: 0.25)
                    .stroke(Self.blue, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .rotationEffect(.degrees(turn * 360 - 90))
            }
            .frame(width: 9, height: 9)
        }
        .accessibilityLabel("Running")
    }
}
