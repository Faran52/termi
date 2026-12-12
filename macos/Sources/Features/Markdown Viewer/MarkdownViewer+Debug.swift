#if DEBUG
import Foundation

extension MarkdownViewer {
    /// Debug builds only: if TERMI_DEBUG_OPEN_MARKDOWN names a Markdown file,
    /// open it in the viewer beside the first terminal once one exists. Lets the
    /// viewer be checked without a Cmd+click.
    @MainActor
    static func debugOpenAtLaunch() {
        guard let path = ProcessInfo.processInfo.environment["TERMI_DEBUG_OPEN_MARKDOWN"] else { return }
        let url = URL(filePath: NSString(string: path).standardizingPath)
        guard canOpen(url) else { return }
        Task { @MainActor in
            for _ in 0..<50 {
                if let surface = TerminalController.all.first?.focusedSurface {
                    surface.showMarkdown(url)
                    return
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
}
#endif
