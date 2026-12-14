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
        case .appearance: ["background", "opacity", "blur", "padding", "cursor", "blink", "splits", "dim", "panes"]
        case .themes: ["theme", "colours", "colors", "dark", "light", "system appearance", "palette"]
        case .text: ["font", "size", "line height", "preview"]
        case .window: ["restore", "relaunch", "closing", "quit", "last window"]
        case .notifications: ["notifications", "long commands", "finishes", "bell"]
        case .input: ["keyboard", "mouse", "option", "alt", "click", "clipboard", "copy", "select", "osc 52"]
        case .advanced: ["settings.json", "file", "reload", "errors"]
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
            Color.clear.frame(height: 30)
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search", text: $query)
                    .textFieldStyle(.plain)
                    .onSubmit { if let first = pages.first { page = first } }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.quinary, in: .rect(cornerRadius: 8))
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
            List(pages, selection: Binding(get: { page }, set: { if let new = $0 { page = new } })) { item in
                Label {
                    Text(item.rawValue)
                } icon: {
                    IconTile(page: item)
                }
                .tag(item)
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .onChange(of: query) {
                if !page.matches(query), let first = pages.first { page = first }
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
    }
}

/// A page's SF Symbol in white on a rounded tile of its colour, as in System Settings.
private struct IconTile: View {
    let page: SettingsPage

    var body: some View {
        Image(systemName: page.symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 20, height: 20)
            .background(page.tint.gradient, in: .rect(cornerRadius: 5.5))
    }
}
