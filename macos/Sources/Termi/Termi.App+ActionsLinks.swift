import AppKit
import TermiKit

/// Action handlers for links.
extension Termi.App {
    static func openURL(
        _ v: termi_action_open_url_s,
        target: termi_target_s
    ) -> Bool {
        let action = Termi.Action.OpenURL(c: v)

        // OSC 8 targets are producer-controlled terminal output. Keep them
        // out of the unrestricted generic opener so unsafe local files and
        // deceptive targets cannot reach Launch Services directly.
        if action.kind == .osc8 {
            return openUntrustedURL(action.url)
        }

        // A path with a line number, as in an error, opens in the editor there.
        if action.kind == .unknown, let location = fileLocation(action.url, target: target) {
            LineEditor.open(location)
            return true
        }

        // If the URL doesn't have a valid scheme we assume its a file path. The URL
        // initializer will gladly take invalid URLs (e.g. plain file paths) and turn
        // them into schema-less URLs, but these won't open properly in text editors.
        // See: upstream #8763
        let url: URL
        if let candidate = URL(string: action.url), candidate.scheme != nil {
            url = candidate
        } else {
            // Expand ~ to the user's home directory so that file paths
            // like ~/Documents/file.txt resolve correctly.
            let expandedPath = NSString(string: action.url).standardizingPath
            url = URL(filePath: expandedPath)
        }

        // Cmd+clicked Markdown files open in the viewer beside the terminal.
        if action.kind == .unknown || action.kind == .text,
           target.tag == TERMI_TARGET_SURFACE,
           let surface = target.target.surface,
           let surfaceView = self.surfaceView(from: surface),
           MarkdownViewer.canOpen(url) {
            surfaceView.showMarkdown(url)
            return true
        }

        // Unknown URLs are as untrusted as OSC 8 but may be plain paths,
        // which UntrustedURL rejects, so check the file URL built above.
        // Values with unsafe characters are passed unchanged so they are
        // rejected before percent-encoding hides them.
        if action.kind == .unknown {
            let hasScheme = URL(string: action.url)?.scheme != nil
            let target = hasScheme || UntrustedURL.containsUnsafeCharacters(action.url)
                ? action.url
                : url.absoluteString
            return openUntrustedURL(target)
        }

        switch action.kind {
        case .text:
            // Open with the default editor for `*.termi` file or just system text editor
            let editor = NSWorkspace.shared.defaultApplicationURL(forExtension: url.pathExtension) ?? NSWorkspace.shared.defaultTextEditor
            if let textEditor = editor {
                NSWorkspace.shared.open([url], withApplicationAt: textEditor, configuration: NSWorkspace.OpenConfiguration())
                return true
            }

        case .html:
            // The extension will be HTML and we do the right thing automatically.
            break

        case .osc8, .unknown:
            assertionFailure("Untrusted URLs must use the safe-opening policy")
            return true
        }

        // Open with the default application for the URL
        NSWorkspace.shared.open(url)
        return true
    }

    private static func fileLocation(_ text: String, target: termi_target_s) -> FileLocation? {
        guard target.tag == TERMI_TARGET_SURFACE, let surface = target.target.surface else { return nil }
        return FileLocation(text, directory: surfaceView(from: surface)?.pwd)
    }

    @discardableResult
    static func openUntrustedURL(_ value: String) -> Bool {
        let target = UntrustedURL(value)
        switch target.decision {
        case .allow(let url):
            _ = NSWorkspace.shared.open(url)

        case .confirm(let url):
            UntrustedURLAlert.presentConfirmation(
                for: url,
                displayString: target.displayString
            )

        case .deny(let reason):
            UntrustedURLAlert.presentBlock(
                reason: reason,
                displayString: target.displayString
            )
        }

        // Always report OSC 8 actions as handled. Returning false would
        // cause the core to retry with the unrestricted fallback opener.
        return true
    }

    static func setMouseOverLink(
        _ app: termi_app_t,
        target: termi_target_s,
        v: termi_action_mouse_over_link_s) {
        switch target.tag {
        case TERMI_TARGET_APP:
            Termi.logger.warning("mouse over link does nothing with an app target")
            return

        case TERMI_TARGET_SURFACE:
            guard let surface = target.target.surface else { return }
            guard let surfaceView = self.surfaceView(from: surface) else { return }
            guard v.len > 0 else {
                surfaceView.hoverUrl = nil
                return
            }

            let buffer = Data(bytes: v.url!, count: v.len)
            surfaceView.hoverUrl = String(data: buffer, encoding: .utf8)

        default:
            assertionFailure()
        }
    }
}
