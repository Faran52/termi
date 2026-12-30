import Foundation

/// Runs git for the app, off the main actor and with a time limit.
enum GitCommand {
    struct Failure: LocalizedError, Equatable {
        /// Git's own words, or why it didn't run.
        var message: String
        var errorDescription: String? { message }
    }

    /// Git from the developer tools or Homebrew. /usr/bin/git is a shim that
    /// asks to install the command line tools when they're missing, so it's
    /// used only when a real git is there to run.
    static let url: URL? = {
        let candidates = [
            "/opt/homebrew/bin/git",
            "/usr/local/bin/git",
            "/Library/Developer/CommandLineTools/usr/bin/git",
            "/Applications/Xcode.app/Contents/Developer/usr/bin/git",
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(filePath: $0) }
    }()

    /// What git printed. Throws its error text when it fails.
    @concurrent static func run(
        _ arguments: [String], root: String, timeout: Duration = .seconds(10)
    ) async throws -> String {
        guard let url else { throw Failure(message: "Git isn't installed.") }
        let process = Process()
        process.executableURL = url
        process.arguments = ["-C", root] + arguments
        process.standardInput = FileHandle.nullDevice
        // One pipe for both, so neither can fill up while the other is read.
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        // Fail instead of waiting for a password no one can type.
        process.environment = ProcessInfo.processInfo.environment
            .merging(["GIT_TERMINAL_PROMPT": "0"]) { $1 }
        let (exits, exitContinuation) = AsyncStream.makeStream(of: Int32.self)
        process.terminationHandler = { finished in
            exitContinuation.yield(finished.terminationStatus)
            exitContinuation.finish()
        }
        try process.run()
        try? output.fileHandleForWriting.close()

        let limit = Task {
            try await Task.sleep(for: timeout)
            process.terminate()
        }
        defer { limit.cancel() }

        var data = Data()
        for try await byte in output.fileHandleForReading.bytes { data.append(byte) }
        var status: Int32 = -1
        for await code in exits { status = code }

        let text = String(bytes: data, encoding: .utf8) ?? ""
        guard status == 0 else {
            let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
            throw Failure(message: message.isEmpty ? "Git stopped with code \(status)." : message)
        }
        return text
    }
}
