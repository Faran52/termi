import SwiftUI

/// A `TextField` whose selection is a plain `Range<String.Index>?` instead of SwiftUI's
/// `TextSelection`, so search state can store and compare it.
struct SelectionTextField: View {
    private let titleKey: LocalizedStringKey
    @Binding private var text: String
    @Binding private var textSelection: Range<String.Index>?

    init(
        _ titleKey: LocalizedStringKey,
        text: Binding<String>,
        selection: Binding<Range<String.Index>?>
    ) {
        self.titleKey = titleKey
        self._text = text
        self._textSelection = selection
    }

    var body: some View {
        TextField(
            titleKey,
            text: _text,
            selection: Binding(
                get: {
                    if let textSelection {
                        TextSelection(range: textSelection)
                    } else {
                        nil
                    }
                },
                set: { selection in
                    if let selection,
                       case .selection(let range) = selection.indices {
                        self.textSelection = range
                    } else {
                        self.textSelection = nil
                    }
                }
            )
        )
    }
}
