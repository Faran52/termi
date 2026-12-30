import Foundation

/// The tab colours of projects: a colour picked for a tab is remembered for the project its
/// terminal is in, and other tabs in that project get it too (`macos-tab-color-by-project`).
struct ProjectTabColors {
    var defaults: UserDefaults = .termi
    private static let key = "ProjectTabColors"

    /// The project a directory belongs to: its git repository's top folder, or else the
    /// directory itself. Nil for the home folder and /, where anything can go on.
    static func project(of path: String, home: String = NSHomeDirectory()) -> Project? {
        if let repository = GitRepository.find(at: path), repository.root != home {
            return Project(folder: repository.root, isRepository: true)
        }
        let folder = URL(filePath: path, directoryHint: .isDirectory).standardizedFileURL.path
        guard folder != home, folder != "/" else { return nil }
        return Project(folder: folder, isRepository: false)
    }

    struct Project: Equatable, Sendable {
        var folder: String
        var isRepository: Bool
    }

    func color(for project: Project?, mode: Termi.Config.TabColorByProject) -> TerminalTabColor {
        guard let project, mode != .off else { return .none }
        if let data = stored[project.folder] as? Data,
           let color = try? JSONDecoder().decode(TerminalTabColor.self, from: data) { return color }
        guard mode == .automatic, project.isRepository else { return .none }
        return Self.automaticColor(for: project.folder)
    }

    /// Remembers a picked colour. "None" is remembered too, so it wins over an automatic one.
    func remember(_ color: TerminalTabColor, for project: Project) {
        var stored = stored
        stored[project.folder] = try? JSONEncoder().encode(color)
        defaults.set(stored, forKey: Self.key)
    }

    private var stored: [String: Any] { defaults.dictionary(forKey: Self.key) ?? [:] }

    /// The same colour for a folder every time. Swift's own hashes differ between launches.
    static func automaticColor(for folder: String) -> TerminalTabColor {
        let palette: [TerminalTabColor] = [.red, .orange, .yellow, .green, .teal, .blue, .purple, .pink]
        let hash = folder.utf8.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
        return palette[Int((hash >> 32) % UInt64(palette.count))]
    }
}
