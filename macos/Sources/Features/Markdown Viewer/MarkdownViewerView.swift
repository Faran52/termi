import SwiftUI

extension MarkdownViewer {
    /// The viewer pane: a header (file name, Rendered/Source switch, Open in
    /// editor, Close) above the rendered page or the read-only source.
    struct PaneView: View {
        @Bindable var model: Model
        let onClose: () -> Void

        var body: some View {
            VStack(spacing: 0) {
                header
                Divider()
                content
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Markdown viewer")
        }

        private var header: some View {
            HStack(spacing: 8) {
                Image(systemName: "doc.richtext")
                    .foregroundStyle(.secondary)
                Text(model.fileURL.lastPathComponent)
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(model.fileURL.path)

                Spacer(minLength: 8)

                Picker("Display", selection: $model.mode) {
                    ForEach(Mode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

                Button {
                    MarkdownViewer.openInEditor(model.fileURL)
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .help("Open in Editor")

                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .help("Close Viewer (⌘W)")
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .font(.callout)
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .frame(height: 32)
        }

        @ViewBuilder
        private var content: some View {
            if let message = model.errorMessage {
                ContentUnavailableView(
                    "Can't Show This File",
                    systemImage: "doc.questionmark",
                    description: Text(message))
            } else {
                switch model.mode {
                case .rendered:
                    RenderedView(model: model, onClose: onClose)
                case .source:
                    SourceView(text: model.text, onClose: onClose)
                }
            }
        }
    }

    /// The raw Markdown, read-only and selectable, with headings in the accent
    /// colour and syntax markers dimmed.
    struct SourceView: NSViewRepresentable {
        let text: String
        let onClose: () -> Void

        func makeNSView(context: Context) -> NSScrollView {
            let scrollView = NSScrollView()
            scrollView.hasVerticalScroller = true
            scrollView.autohidesScrollers = true

            let textView = TextView(frame: NSRect(origin: .zero, size: scrollView.contentSize))
            textView.minSize = .zero
            textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            textView.isVerticallyResizable = true
            textView.isHorizontallyResizable = false
            textView.autoresizingMask = [.width]
            textView.textContainer?.widthTracksTextView = true
            scrollView.documentView = textView

            textView.isEditable = false
            textView.isSelectable = true
            textView.isRichText = false
            textView.drawsBackground = false
            textView.textContainerInset = NSSize(width: 14, height: 12)
            scrollView.drawsBackground = false
            return scrollView
        }

        func updateNSView(_ scrollView: NSScrollView, context: Context) {
            guard let textView = scrollView.documentView as? TextView else { return }
            textView.onClose = onClose
            guard textView.string != text else { return }
            textView.textStorage?.setAttributedString(SourceView.highlighted(text))
        }

        /// A text view that closes the viewer on Cmd+W while it has focus.
        final class TextView: NSTextView {
            var onClose: (() -> Void)?

            @objc func close(_ sender: Any?) {
                onClose?()
            }

            override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
                if item.action == #selector(close(_:)) { return true }
                return super.validateUserInterfaceItem(item)
            }
        }

        private static let headingPattern = try? NSRegularExpression(pattern: "^#{1,6} .*$", options: .anchorsMatchLines)
        private static let markerPattern = try? NSRegularExpression(
            pattern: #"^\s*([-*+]|\d+\.)(?= )|^\s*>|\*\*|__|`+|\[[ xX]\]|^\s*[-*_]{3,}\s*$"#,
            options: .anchorsMatchLines)

        static func highlighted(_ text: String) -> NSAttributedString {
            let font = NSFont.monospacedSystemFont(ofSize: 12.5, weight: .regular)
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineHeightMultiple = 1.25
            let result = NSMutableAttributedString(string: text, attributes: [
                .font: font,
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: paragraph,
            ])
            let range = NSRange(text.startIndex..., in: text)
            headingPattern?.enumerateMatches(in: text, range: range) { match, _, _ in
                guard let match else { return }
                result.addAttributes([
                    .foregroundColor: NSColor.controlAccentColor,
                    .font: NSFont.monospacedSystemFont(ofSize: 12.5, weight: .semibold),
                ], range: match.range)
            }
            markerPattern?.enumerateMatches(in: text, range: range) { match, _, _ in
                guard let match else { return }
                result.addAttribute(.foregroundColor, value: NSColor.tertiaryLabelColor, range: match.range)
            }
            return result
        }
    }
}
