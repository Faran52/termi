import AppKit

/// The editors that can open a file at a line. macOS has no general way to
/// pass one, so each has its own: a link it handles or a command line tool.
enum LineEditor: Equatable {
    /// Editors that take `scheme://file/path:line:column`.
    case fileLink(scheme: String)
    /// Editors that take `scheme://open?url=file:///path&line=7`.
    case openLink(scheme: String)
    /// WebStorm, IntelliJ IDEA, Android Studio and the others built on it.
    case jetBrains
    case xcode
    case sublimeText

    init?(bundleIdentifier: String) {
        switch bundleIdentifier {
        case "com.microsoft.VSCode": self = .fileLink(scheme: "vscode")
        case "com.microsoft.VSCodeInsiders": self = .fileLink(scheme: "vscode-insiders")
        case "com.vscodium": self = .fileLink(scheme: "vscodium")
        case "com.todesktop.230313mzl4w4u92": self = .fileLink(scheme: "cursor")
        case "dev.zed.Zed": self = .fileLink(scheme: "zed")
        case "com.barebones.bbedit": self = .openLink(scheme: "x-bbedit")
        case "com.macromates.TextMate": self = .openLink(scheme: "txmt")
        case "com.apple.dt.Xcode": self = .xcode
        case "com.sublimetext.4", "com.sublimetext.3": self = .sublimeText
        case "com.google.android.studio": self = .jetBrains
        case let id where id.hasPrefix("com.jetbrains."): self = .jetBrains
        default: return nil
        }
    }

    /// The link to open, for the editors that use one.
    func link(to location: FileLocation) -> URL? {
        var link = URLComponents()
        switch self {
        case .fileLink(let scheme):
            link.scheme = scheme
            link.host = "file"
            link.path = "\(location.file.path):\(location.line):\(location.column ?? 1)"
        case .openLink(let scheme):
            link.scheme = scheme
            link.host = "open"
            link.queryItems = [
                URLQueryItem(name: "url", value: location.file.absoluteString),
                URLQueryItem(name: "line", value: String(location.line)),
            ]
        case .jetBrains, .xcode, .sublimeText:
            return nil
        }
        return link.url
    }

    /// The tool to run, for the editors that use one.
    func command(for location: FileLocation, app: URL) -> (tool: URL, arguments: [String])? {
        switch self {
        case .fileLink, .openLink:
            nil
        case .jetBrains:
            // A new instance hands the file to the running one and quits.
            (URL(filePath: "/usr/bin/open"),
             ["-na", app.path, "--args", "--line", String(location.line), location.file.path])
        case .xcode:
            (app.appending(path: "Contents/Developer/usr/bin/xed"),
             ["--line", String(location.line), location.file.path])
        case .sublimeText:
            (app.appending(path: "Contents/SharedSupport/bin/subl"),
             ["\(location.file.path):\(location.line):\(location.column ?? 1)"])
        }
    }

    /// Opens the file at its line in the default editor for its type, or else
    /// in the default text editor. If neither can go to a line, it just opens
    /// the file.
    ///
    /// Editors only show a file, so this is safe for scripts, unlike opening
    /// them with their default app, which may run them.
    @MainActor
    static func open(_ location: FileLocation) {
        let workspace = NSWorkspace.shared
        let defaultApp = workspace.defaultApplicationURL(forExtension: location.file.pathExtension)
        let apps = [defaultApp, workspace.defaultTextEditor]
        for app in apps.compactMap(\.self) {
            guard let identifier = Bundle(url: app)?.bundleIdentifier,
                  let editor = LineEditor(bundleIdentifier: identifier) else { continue }

            if let link = editor.link(to: location) {
                workspace.open([link], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
                return
            }
            if let command = editor.command(for: location, app: app) {
                do {
                    try Process.run(command.tool, arguments: command.arguments)
                    return
                } catch {
                    Termi.logger.warning("could not open a file at its line: \(error)")
                }
            }
        }

        var app = workspace.defaultTextEditor
        if case .allow = UntrustedURL(location.file.absoluteString).decision { app = defaultApp ?? app }
        guard let app else { return }
        workspace.open([location.file], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }
}
