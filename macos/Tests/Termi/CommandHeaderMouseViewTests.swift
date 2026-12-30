import AppKit
import Testing
@testable import Termi

@MainActor
struct CommandHeaderMouseViewTests {
    private final class ScrollRecorder: NSView {
        var count = 0
        override func scrollWheel(with event: NSEvent) { count += 1 }
    }

    @Test func scrollingReachesTheTerminal() throws {
        let terminal = ScrollRecorder()
        let view = CommandHeaderMouseView()
        view.scrollTarget = terminal
        let cgEvent = try #require(CGEvent(
            scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 1, wheel2: 0, wheel3: 0
        ))
        view.scrollWheel(with: try #require(NSEvent(cgEvent: cgEvent)))
        #expect(terminal.count == 1)
    }
}
