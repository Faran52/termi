import Foundation

/// The git repository a directory belongs to, found by reading `.git` files
/// without running git.
struct GitRepository: Equatable, Sendable {
    /// The work tree's top directory (the one holding `.git`).
    var root: String
    /// The current branch, or the short commit when HEAD is detached. Nil when
    /// HEAD can't be read.
    var branch: String?

    /// The repository containing `path`, or nil outside a repository.
    static func find(at path: String) -> GitRepository? {
        let fileManager = FileManager.default
        var directory = URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL
        while true {
            let dotGit = directory.appending(path: ".git")
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) {
                return GitRepository(
                    root: directory.path,
                    branch: branch(dotGit: dotGit, isDirectory: isDirectory.boolValue, in: directory))
            }
            let parent = directory.deletingLastPathComponent()
            if parent.path == directory.path { return nil }
            directory = parent
        }
    }

    private static func branch(dotGit: URL, isDirectory: Bool, in directory: URL) -> String? {
        var gitDir = dotGit
        if !isDirectory {
            // Worktrees and submodules: ".git" is a file with "gitdir: <path>".
            guard let contents = try? String(contentsOf: dotGit, encoding: .utf8),
                  let line = contents.split(separator: "\n").first,
                  line.hasPrefix("gitdir: ") else { return nil }
            let target = String(line.dropFirst("gitdir: ".count))
            gitDir = target.hasPrefix("/")
                ? URL(filePath: target, directoryHint: .isDirectory)
                : directory.appending(path: target, directoryHint: .isDirectory)
        }
        guard let head = try? String(contentsOf: gitDir.appending(path: "HEAD"), encoding: .utf8)
        else { return nil }
        let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("ref: refs/heads/") {
            return String(trimmed.dropFirst("ref: refs/heads/".count))
        }
        return trimmed.isEmpty ? nil : String(trimmed.prefix(7))
    }
}

/// Whether work trees have uncommitted changes, shared by every pane so panes
/// in one repository run one check. Checks run `git status` off the main actor,
/// at most once per `maxAge` per repository, never take git's index lock, and
/// give up after a few seconds.
actor GitDirtyChecker {
    static let shared = GitDirtyChecker()

    private struct Entry {
        var dirty: Bool?
        var checkedAt: ContinuousClock.Instant
    }

    private var entries: [String: Entry] = [:]
    private var inFlight: [String: Task<Bool?, Never>] = [:]

    /// Git from the developer tools or Homebrew. /usr/bin/git is a shim that
    /// asks to install the command line tools when they're missing, so it's
    /// used only when a real git is there to run.
    private static let gitURL: URL? = {
        let candidates = [
            "/opt/homebrew/bin/git",
            "/usr/local/bin/git",
            "/Library/Developer/CommandLineTools/usr/bin/git",
            "/Applications/Xcode.app/Contents/Developer/usr/bin/git",
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(filePath: $0) }
    }()

    /// True when the work tree at `root` has uncommitted changes (untracked
    /// files included), false when clean, nil when it can't be told.
    func isDirty(root: String, maxAge: Duration) async -> Bool? {
        let now = ContinuousClock.now
        if let entry = entries[root], now - entry.checkedAt < maxAge { return entry.dirty }
        if let task = inFlight[root] { return await task.value }
        guard let gitURL = Self.gitURL else { return nil }

        let task = Task.detached(priority: .utility) { await Self.runStatus(git: gitURL, root: root) }
        inFlight[root] = task
        let dirty = await task.value
        inFlight[root] = nil
        entries[root] = Entry(dirty: dirty, checkedAt: .now)
        return dirty
    }

    /// Runs `git status --porcelain` and stops at the first byte of output.
    private static func runStatus(git: URL, root: String) async -> Bool? {
        let process = Process()
        process.executableURL = git
        process.arguments = [
            "--no-optional-locks", "-C", root,
            "status", "--porcelain", "--untracked-files=normal", "--ignore-submodules=dirty",
        ]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        let (exits, exitContinuation) = AsyncStream.makeStream(of: Int32.self)
        process.terminationHandler = { finished in
            exitContinuation.yield(finished.terminationStatus)
            exitContinuation.finish()
        }
        do { try process.run() } catch { return nil }
        try? output.fileHandleForWriting.close()

        // A huge or slow repository must not keep a git running for long.
        let timeout = Task {
            try await Task.sleep(for: .seconds(5))
            process.terminate()
        }
        defer { timeout.cancel() }

        var sawOutput = false
        do {
            for try await _ in output.fileHandleForReading.bytes {
                sawOutput = true
                break
            }
        } catch {
            sawOutput = false
        }
        if sawOutput, process.isRunning { process.terminate() }

        var status: Int32 = -1
        for await code in exits { status = code }
        if sawOutput { return true }
        return status == 0 ? false : nil
    }
}
