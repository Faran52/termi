import AppKit
import Markdown
import Observation

/// A read-only Markdown viewer shown as a pane beside a terminal.
///
/// Cmd+clicking a Markdown file path in the terminal opens it here instead of
/// in an external editor. The pane reloads when the file changes on disk.
enum MarkdownViewer {
    /// File extensions that open in the viewer.
    static let fileExtensions: Set<String> = ["md", "markdown", "mdown", "mkd", "mkdn"]

    /// Files larger than this are refused, to keep rendering responsive.
    static let maxFileSize = 5 * 1024 * 1024

    /// True if the URL points at an existing, readable Markdown file.
    static func canOpen(_ url: URL) -> Bool {
        guard url.isFileURL, fileExtensions.contains(url.pathExtension.lowercased()) else { return false }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return false }
        return !isDirectory.boolValue && FileManager.default.isReadableFile(atPath: url.path)
    }

    /// The Markdown file a drop should open: the only thing dropped, and one
    /// the viewer can open. Several files are dropped to get their paths.
    static func droppedFile(on pasteboard: NSPasteboard) -> URL? {
        let urls = pasteboard.termiFileURLs
        guard pasteboard.pasteboardItems?.count == 1, let url = urls.first, canOpen(url) else { return nil }
        return url
    }

    /// Opens the file in the user's editor for its type, or the system text editor.
    static func openInEditor(_ url: URL) {
        let editor = NSWorkspace.shared.defaultApplicationURL(forExtension: url.pathExtension)
            ?? NSWorkspace.shared.defaultTextEditor
        guard let editor else {
            NSWorkspace.shared.open(url)
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }

    enum Mode: String, CaseIterable, Identifiable {
        case rendered
        case source

        var id: Self { self }

        var title: String {
            switch self {
            case .rendered: "Rendered"
            case .source: "Source"
            }
        }
    }

    /// The state of one viewer pane: which file, its contents and the display mode.
    @MainActor
    @Observable
    final class Model {
        private(set) var fileURL: URL

        /// The raw Markdown text.
        private(set) var text: String = ""

        /// The rendered HTML body (without the surrounding document).
        private(set) var bodyHTML: String = ""

        /// Set when the file can't be read; the pane shows it instead of the content.
        private(set) var errorMessage: String?

        var mode: Mode = .rendered

        @ObservationIgnored private var lastSignature: FileSignature?
        @ObservationIgnored private var watchTask: Task<Void, Never>?

        init(fileURL: URL) {
            self.fileURL = fileURL.standardizedFileURL
            reload()
            startWatching()
        }

        isolated deinit {
            watchTask?.cancel()
        }

        /// Shows a different file in this pane.
        func open(_ url: URL) {
            let url = url.standardizedFileURL
            guard url != fileURL else { return }
            fileURL = url
            lastSignature = nil
            reload()
        }

        /// Stops watching the file. Called when the pane closes.
        func stop() {
            watchTask?.cancel()
            watchTask = nil
        }

        /// Reads the file and re-renders it.
        func reload() {
            lastSignature = FileSignature(url: fileURL)
            do {
                let data = try Data(contentsOf: fileURL)
                guard data.count <= MarkdownViewer.maxFileSize else {
                    show(error: "This file is larger than \(MarkdownViewer.maxFileSize / 1024 / 1024) MB.")
                    return
                }
                guard let text = String(bytes: data, encoding: .utf8) else {
                    show(error: "This file isn't UTF-8 text.")
                    return
                }
                self.text = text
                self.bodyHTML = HTMLFormatter.format(Document(parsing: text))
                self.errorMessage = nil
            } catch {
                show(error: error.localizedDescription)
            }
        }

        private func show(error message: String) {
            text = ""
            bodyHTML = ""
            errorMessage = message
        }

        /// Polls the file's modification date and size twice a second. Editors
        /// replace files in many ways (atomic rename, truncate and write), and
        /// polling the path catches all of them.
        private func startWatching() {
            watchTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(500))
                    guard let self else { return }
                    let signature = FileSignature(url: self.fileURL)
                    if signature != self.lastSignature {
                        self.reload()
                    }
                }
            }
        }
    }

    /// Enough of a file's metadata to notice that it changed.
    private struct FileSignature: Equatable {
        let modified: Date?
        let size: Int?

        init?(url: URL) {
            guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]) else {
                return nil
            }
            modified = values.contentModificationDate
            size = values.fileSize
        }
    }
}
