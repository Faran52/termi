import Foundation
import Testing
@testable import Termi

/// Tests for opening a file at a line.
struct FileLocationTests {
    /// Calls `body` with a folder that holds `src/my cart.js`.
    private func withProject(_ body: (URL) throws -> Void) throws {
        let project = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let source = project.appending(path: "src")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: project) }
        try "x".write(to: source.appending(path: "my cart.js"), atomically: true, encoding: .utf8)
        try body(project)
    }

    @Test func readsLineAndColumn() throws {
        try withProject { project in
            let short = try #require(FileLocation("src/my cart.js:7", directory: project.path))
            #expect(short.file.lastPathComponent == "my cart.js")
            #expect(short.line == 7 && short.column == nil)

            let full = try #require(FileLocation("\(project.path)/src/my cart.js:7:12", directory: nil))
            #expect(full.line == 7 && full.column == 12)
        }
    }

    @Test(arguments: ["src/my cart.js", "src/my cart.js:0", "src/none.js:7", "src:7", "https://localhost:3000", "x:"])
    func ignoresOtherText(_ text: String) throws {
        try withProject { #expect(FileLocation(text, directory: $0.path) == nil) }
    }

    @Test func buildsWhatEachEditorNeeds() throws {
        try withProject { project in
            let location = try #require(FileLocation("src/my cart.js:7:12", directory: project.path))
            let path = location.file.path(percentEncoded: true)
            let app = URL(filePath: "/Applications/Editor.app")

            let code = try #require(LineEditor(bundleIdentifier: "com.microsoft.VSCode"))
            #expect(code.link(to: location)?.absoluteString == "vscode://file\(path):7:12")
            #expect(code.command(for: location, app: app) == nil)

            let bbedit = try #require(LineEditor(bundleIdentifier: "com.barebones.bbedit"))
            #expect(bbedit.link(to: location)?.query()?.hasSuffix("&line=7") == true)

            let xcode = try #require(LineEditor(bundleIdentifier: "com.apple.dt.Xcode"))
            #expect(xcode.link(to: location) == nil)
            #expect(xcode.command(for: location, app: app)?.arguments == ["--line", "7", location.file.path])

            let webStorm = try #require(LineEditor(bundleIdentifier: "com.jetbrains.WebStorm"))
            #expect(webStorm.command(for: location, app: app)?.arguments
                == ["-na", app.path, "--args", "--line", "7", location.file.path])

            #expect(LineEditor(bundleIdentifier: "com.apple.TextEdit") == nil)
        }
    }
}
