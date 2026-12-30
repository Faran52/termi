import Foundation

/// A place in a file, as compilers and stack traces print it:
/// `src/cart.js:7` or `src/cart.js:7:12`.
struct FileLocation: Equatable {
    let file: URL
    let line: Int
    let column: Int?

    /// Nil unless the text ends in a line number and names an existing file.
    /// Relative paths are looked up in `directory`.
    init?(_ text: String, directory: String?) {
        guard let match = text.wholeMatch(of: #/(.+?):(\d{1,9})(?::(\d{1,9}))?/#),
              let line = Int(match.2), line > 0,
              !UntrustedURL.containsUnsafeCharacters(text) else { return nil }

        let path = NSString(string: String(match.1)).expandingTildeInPath
        let base = directory.map { URL(filePath: $0, directoryHint: .isDirectory) }
        guard path.hasPrefix("/") || base != nil else { return nil }

        let file = URL(filePath: path, relativeTo: base).standardizedFileURL
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: file.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else { return nil }

        self.file = file
        self.line = line
        self.column = match.3.flatMap { Int($0) }
    }
}
