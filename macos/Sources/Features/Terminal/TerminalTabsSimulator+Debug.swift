#if DEBUG
import AppKit

/// Debug builds only: TERMI_SIMULATE_TABS=<selected index> opens the tabs of
/// the tab mockup (.termi/final-look.html) at launch, with their colours,
/// titles and activity (idle, running, bell, finished answer, failed), and selects one. Lets the
/// tab marks, coloured titles and tooltips be checked without driving the UI.
@MainActor
enum TerminalTabsSimulator {
    private struct Tab {
        let title: String
        let color: TerminalTabColor
        let activity: TabActivityMark
        let command: String?
    }

    private static let tabs: [Tab] = [
        Tab(title: "termi", color: .none, activity: .none, command: nil),
        Tab(title: "zig build", color: .purple, activity: .running, command: "zig build test"),
        Tab(title: "~/Downloads", color: .green, activity: .bell, command: nil),
        Tab(title: "Fix the tests", color: .blue, activity: .done, command: "claude"),
        Tab(title: "deploy", color: .red, activity: .failed, command: "make deploy"),
    ]

    static func simulateAtLaunch(_ termi: Termi.App) {
        guard let value = ProcessInfo.processInfo.environment["TERMI_SIMULATE_TABS"],
              let selected = Int(value), tabs.indices.contains(selected) else { return }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard let first = NSApp.windows.compactMap({ $0.windowController as? TerminalController }).first,
                  let window = first.window else { return }

            var controllers = [first]
            for _ in tabs.dropFirst() {
                guard let controller = TerminalController.newTab(termi, from: window) else { return }
                controllers.append(controller)
            }
            try? await Task.sleep(for: .seconds(1))

            for (tab, controller) in zip(tabs, controllers) {
                (controller.window as? TerminalWindow)?.tabColor = tab.color
                controller.titleOverride = tab.title
            }

            // Select first, so a bell in another tab leaves its dot.
            controllers[selected].window?.makeKeyAndOrderFront(nil)
            try? await Task.sleep(for: .seconds(0.5))

            for (tab, controller) in zip(tabs, controllers) {
                guard let surface = controller.focusedSurface else { continue }
                switch tab.activity {
                case .running:
                    surface.commandStatus.start(at: .now.addingTimeInterval(-134))
                    surface.commandStatus.noteTitle(tab.command ?? "")
                case .failed:
                    surface.commandStatus.start()
                    surface.commandStatus.noteTitle(tab.command ?? "")
                    surface.commandStatus.finish(exitCode: 2, duration: .seconds(3))
                case .bell:
                    NotificationCenter.default.post(Termi.Message.BellDidRing(surface: surface), subject: surface)
                case .done:
                    surface.commandStatus.start()
                    surface.commandStatus.noteTitle(tab.command ?? "")
                    surface.commandStatus.noteTitle("◐ \(tab.title)")
                    // The tab's observation has to see the work before it ends.
                    try? await Task.sleep(for: .seconds(0.2))
                    surface.commandStatus.noteTitle("✳ \(tab.title)")
                case .none:
                    break
                }
            }
        }
    }
}
#endif
