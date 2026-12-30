import SwiftUI

/// The Settings window: a curated set of options on seven pages, laid out like macOS System
/// Settings (a fixed sidebar with search and coloured icon tiles, the page title centred above
/// its groups). Everything else stays in settings.json (Advanced opens it).
///
/// A plain HStack rather than NavigationSplitView: the split view's sidebar toggle falls into a
/// toolbar overflow menu while the sidebar expands, and removing it shrinks the titlebar and the sidebar.
struct SettingsView: View {
    let model: SettingsModel
    let actions: SettingsActions
    @State private var page: SettingsPage = .appearance
    @State private var query = ""

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(page: $page, query: $query)
                .frame(width: 200)
                .padding(8)
            VStack(spacing: 0) {
                Text(page.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(height: 44)
                    .accessibilityAddTraits(.isHeader)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if let problem = model.problem {
                            Label(problem, systemImage: "exclamationmark.triangle.fill")
                                .symbolRenderingMode(.multicolor)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        content
                    }
                    .environment(\.settingsModel, model)
                    .environment(\.settingsQuery, query)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 20)
                }
                .scrollEdgeEffectStyle(.soft, for: .top)
            }
            .frame(maxWidth: .infinity)
        }
        .ignoresSafeArea(edges: .top)
        .frame(minWidth: 760, minHeight: 520)
    }

    @ViewBuilder private var content: some View {
        switch page {
        case .appearance: AppearancePage(model: model)
        case .themes: ThemesPage(model: model)
        case .text: TextPage(model: model)
        case .window: WindowPage(model: model)
        case .notifications: NotificationsPage(model: model)
        case .input: InputPage(model: model)
        case .advanced: AdvancedPage(model: model, actions: actions)
        }
    }
}

/// What the Advanced page's buttons do; the controller fills these in.
struct SettingsActions {
    var openFile: @MainActor () -> Void
    var reload: @MainActor () -> Void
    var showErrors: @MainActor () -> Void
    var errorCount: @MainActor () -> Int
}

enum SettingsPage: String, CaseIterable, Identifiable {
    case appearance = "Appearance"
    case themes = "Themes"
    case text = "Text"
    case window = "Window"
    case notifications = "Notifications"
    case input = "Input & clipboard"
    case advanced = "Advanced"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .appearance: "circle.lefthalf.filled"
        case .themes: "paintpalette.fill"
        case .text: "textformat"
        case .window: "macwindow"
        case .notifications: "bell.fill"
        case .input: "keyboard.fill"
        case .advanced: "gearshape.fill"
        }
    }

    var tint: Color {
        switch self {
        case .appearance: .blue
        case .themes: .purple
        case .text: .orange
        case .window: .teal
        case .notifications: .red
        case .input: Color(white: 0.56)
        case .advanced: Color(white: 0.39)
        }
    }

    /// The row labels on the page, so search finds a page by what is on it.
    var keywords: [String] {
        switch self {
        case .appearance: ["background", "opacity", "blur", "padding", "contrast", "cursor", "blink", "smooth",
                       "splits", "dim", "panes"]
        case .themes: ["theme", "colours", "colors", "dark", "light", "system appearance", "palette"]
        case .text: ["font", "size", "line height", "preview"]
        case .window: ["restore", "relaunch", "closing", "quit", "last window", "tabs", "tab colours", "project",
                   "folder", "title bar", "bottom bar", "attach"]
        case .notifications: ["notifications", "long commands", "finishes", "bell", "claude code", "agent"]
        case .input: ["keyboard", "mouse", "option", "alt", "click", "clipboard", "copy", "select", "osc 52", "hide",
                  "focus", "password", "secure", "zsh", "suggestions", "fzf"]
        case .advanced: ["settings.json", "file", "reload", "errors", "updates"]
        }
    }

    func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return ([rawValue] + keywords).contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

/// The glass sidebar: room for the traffic lights, a search field, then the pages.
private struct SettingsSidebar: View {
    @Binding var page: SettingsPage
    @Binding var query: String

    var body: some View {
        let pages = SettingsPage.allCases.filter { $0.matches(query) }
        VStack(alignment: .leading, spacing: 0) {
            // Clears the traffic lights with a gap, as System Settings does.
            Color.clear.frame(height: 42)
            SettingsSearchField("Search", text: $query)
                .onSubmit { if let first = pages.first { page = first } }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
            List(pages, selection: Binding(get: { page }, set: { if let new = $0 { page = new } })) { item in
                // An HStack, not a Label: the sidebar list restyles a Label's icon (size and
                // tint), which blew the glyphs up past their tiles.
                HStack(spacing: 8) {
                    IconTile(page: item)
                    Text(item.rawValue)
                }
                .tag(item)
            }
            .listStyle(.sidebar)
            .overlay {
                if pages.isEmpty { Text("No results").foregroundStyle(.secondary) }
            }
            .scrollContentBackground(.hidden)
            .onChange(of: query) {
                if !page.matches(query), let first = pages.first { page = first }
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
    }
}

/// A search field in the window's style, with a button that clears it.
struct SettingsSearchField: View {
    let prompt: String
    @Binding var text: String

    init(_ prompt: String, text: Binding<String>) {
        self.prompt = prompt
        self._text = text
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
            if !text.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 24)
        .background(.quinary, in: .rect(cornerRadius: 7))
    }
}

/// A page's SF Symbol in white on a rounded tile of its colour, as in System Settings.
private struct IconTile: View {
    let page: SettingsPage

    var body: some View {
        // The glyph is sized by frame, so every tile has the same inset whatever the symbol.
        Image(systemName: page.symbol)
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(.white)
            .frame(width: 12, height: 12)
            .frame(width: 20, height: 20)
            .background(page.tint.gradient, in: .rect(cornerRadius: 5))
    }
}
