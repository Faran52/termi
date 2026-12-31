import AppKit
import Testing
@testable import Termi

struct MarkdownDropTests {
    /// Creates the named files, puts them on a private pasteboard and returns
    /// the name of the file the drop would open.
    private func opened(dropping names: [String]) throws -> String? {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let urls = names.map { folder.appending(path: $0) }
        for url in urls {
            try Data("# Title".utf8).write(to: url)
        }

        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.writeObjects(urls.map { $0 as NSURL })
        return MarkdownViewer.droppedFile(on: pasteboard)?.lastPathComponent
    }

    @Test(arguments: ["notes.md", "NOTES.MD", "read me.markdown"])
    func oneMarkdownFileOpens(name: String) throws {
        #expect(try opened(dropping: [name]) == name)
    }

    @Test func otherDropsPasteTheirPaths() throws {
        #expect(try opened(dropping: ["notes.txt"]) == nil)
        #expect(try opened(dropping: ["a.md", "b.md"]) == nil)
    }

    @Test func droppedTextIsNotAFile() {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("/tmp/notes.md", forType: .string)
        #expect(MarkdownViewer.droppedFile(on: pasteboard) == nil)
    }
}
