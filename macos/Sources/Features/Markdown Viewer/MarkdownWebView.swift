import SwiftUI
import WebKit

extension MarkdownViewer {
    /// Shows rendered Markdown in a locked-down web view.
    ///
    /// The document is untrusted: it may contain raw HTML. Page JavaScript is
    /// off, a Content-Security-Policy blocks every remote load, and every
    /// navigation except our own load is cancelled. Clicked links go through
    /// Termi's untrusted-URL policy, except Markdown files, which open here.
    struct RenderedView: NSViewRepresentable {
        let model: Model
        let onClose: () -> Void

        func makeCoordinator() -> Coordinator {
            Coordinator(model: model)
        }

        func makeNSView(context: Context) -> WebView {
            let configuration = WKWebViewConfiguration()
            configuration.defaultWebpagePreferences.allowsContentJavaScript = false
            configuration.websiteDataStore = .nonPersistent()

            let view = WebView(frame: .zero, configuration: configuration)
            view.allowsLinkPreview = false
            view.allowsBackForwardNavigationGestures = false
            view.navigationDelegate = context.coordinator
            view.onClose = onClose
            context.coordinator.update(view)
            return view
        }

        func updateNSView(_ view: WebView, context: Context) {
            view.onClose = onClose
            context.coordinator.model = model
            context.coordinator.update(view)
        }

        /// A web view that closes the viewer on Cmd+W (the File > Close menu
        /// item's `close:` action) while it has focus.
        final class WebView: WKWebView {
            var onClose: (() -> Void)?

            @objc func close(_ sender: Any?) {
                onClose?()
            }

            override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
                if item.action == #selector(close(_:)) { return true }
                return super.validateUserInterfaceItem(item)
            }
        }

        @MainActor
        final class Coordinator: NSObject, WKNavigationDelegate {
            var model: Model

            private var loadedFile: URL?
            private var loadedBody: String?
            private var allowNextLoad = false

            init(model: Model) {
                self.model = model
            }

            /// Loads the page for a new file, or swaps the body in place when only
            /// the content changed so the scroll position survives a reload.
            func update(_ view: WKWebView) {
                let file = model.fileURL
                let body = model.bodyHTML
                guard file != loadedFile || body != loadedBody else { return }

                if file == loadedFile, loadedBody != nil {
                    loadedBody = body
                    Task {
                        do {
                            _ = try await view.callAsyncJavaScript(
                                "document.body.innerHTML = html",
                                arguments: ["html": body],
                                contentWorld: .defaultClient)
                        } catch {
                            self.load(body, file: file, into: view)
                        }
                    }
                } else {
                    load(body, file: file, into: view)
                }
            }

            private func load(_ body: String, file: URL, into view: WKWebView) {
                loadedFile = file
                loadedBody = body
                allowNextLoad = true
                view.loadHTMLString(
                    MarkdownViewer.htmlDocument(body: body),
                    baseURL: file.deletingLastPathComponent())
            }

            func webView(
                _ webView: WKWebView,
                decidePolicyFor navigationAction: WKNavigationAction
            ) async -> WKNavigationActionPolicy {
                if allowNextLoad, navigationAction.navigationType == .other {
                    allowNextLoad = false
                    return .allow
                }

                if navigationAction.navigationType == .linkActivated,
                   let url = navigationAction.request.url {
                    open(link: url)
                }
                return .cancel
            }

            private func open(link url: URL) {
                if url.isFileURL {
                    // In-page anchors resolve against the base directory; there
                    // is nothing to scroll to, so ignore them.
                    var withoutFragment = URLComponents(url: url, resolvingAgainstBaseURL: true)
                    withoutFragment?.fragment = nil
                    let target = withoutFragment?.url ?? url
                    if target.standardizedFileURL == model.fileURL.deletingLastPathComponent().standardizedFileURL
                        || target.standardizedFileURL == model.fileURL {
                        return
                    }
                    if MarkdownViewer.canOpen(target) {
                        model.open(target)
                        return
                    }
                }
                Termi.App.openUntrustedURL(url.absoluteString)
            }
        }
    }

    /// Wraps a rendered body in a full HTML document with the viewer's styles.
    static func htmlDocument(body: String) -> String {
        """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src file: data:">
        <meta name="color-scheme" content="light dark">
        <style>\(stylesheet)</style>
        </head>
        <body>\(body)</body>
        </html>
        """
    }

    private static let stylesheet = """
        :root { color-scheme: light dark; --text: #1d1d1f; --body: #333336; --dim: #6e6e73; --line: #d2d2d7;
                --code: #f2f2f4; --accent: #0066cc; --bg: #ffffff; }
        @media (prefers-color-scheme: dark) {
          :root { --text: #ececf0; --body: #d8d8de; --dim: #8e8e96; --line: #3a3a3e; --code: #2a2a2e;
                  --accent: #4aa3ff; --bg: #202023; }
        }
        html { background: var(--bg); }
        body { margin: 0; padding: 18px 26px 32px; font: 14px/1.6 -apple-system, BlinkMacSystemFont, sans-serif;
               color: var(--body); word-wrap: break-word; }
        h1, h2, h3, h4, h5, h6 { color: var(--text); line-height: 1.3; margin: 1.2em 0 0.4em; }
        body > :first-child { margin-top: 0; }
        h1 { font-size: 22px; padding-bottom: 6px; border-bottom: 1px solid var(--line); }
        h2 { font-size: 17px; }
        h3 { font-size: 15px; }
        h4, h5, h6 { font-size: 14px; }
        p, ul, ol, blockquote, pre, table { margin: 6px 0 10px; }
        ul, ol { padding-left: 22px; }
        li:has(> input[type=checkbox]) { list-style: none; margin-left: -20px; }
        li > p { margin: 0; }
        li > input[type=checkbox] + p { display: inline; }
        input[type=checkbox] { margin: 0 6px 0 0; vertical-align: middle; }
        a { color: var(--accent); text-decoration: none; }
        a:hover { text-decoration: underline; }
        code { font: 12.5px ui-monospace, Menlo, monospace; background: var(--code); padding: 1px 5px; border-radius: 4px; }
        pre { background: var(--code); padding: 10px 12px; border-radius: 8px; overflow-x: auto; }
        pre code { background: none; padding: 0; font-size: 12.5px; line-height: 1.5; }
        blockquote { margin-left: 0; padding: 0 12px; color: var(--dim); border-left: 3px solid var(--line); }
        table { border-collapse: collapse; font-size: 13px; display: block; overflow-x: auto; }
        th, td { border: 1px solid var(--line); padding: 4px 10px; }
        th { background: color-mix(in srgb, var(--text) 5%, transparent); }
        hr { border: none; border-top: 1px solid var(--line); margin: 16px 0; }
        img { max-width: 100%; }
        """
}
