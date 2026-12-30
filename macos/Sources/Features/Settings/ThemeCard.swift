import AppKit
import SwiftUI

/// A heading with "Show all N", then the themes four to a row: one row until expanded.
struct ThemeSection: View {
    let title: String
    let themes: [ThemeFile]
    let choice: ThemeChoice
    let model: SettingsModel
    /// Shows every theme and no "Show all", as for search results.
    var showsAll = false
    @State private var expanded = false

    private static let perRow = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingsHeading(title) {
                if themes.count > Self.perRow, !showsAll {
                    Button(expanded ? "Show less" : "Show all \(themes.count)") { expanded.toggle() }
                        .buttonStyle(.link)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: Self.perRow),
                      spacing: 12) {
                ForEach(shown) { theme in
                    ThemeCard(theme: theme, selected: choice.names.contains(theme.name)) {
                        model.set("theme", choice.picking(theme).value)
                    }
                    .onHover { model.hoverTheme(theme.name, inside: $0) }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    /// Every theme when expanded; else the first row, with a selected theme that falls
    /// outside it taking the first place.
    private var shown: [ThemeFile] {
        guard !expanded, !showsAll else { return themes }
        let row = Array(themes.prefix(Self.perRow))
        guard let selected = themes.first(where: { choice.names.contains($0.name) }),
              !row.contains(selected) else { return row }
        return [selected] + row.prefix(Self.perRow - 1)
    }
}

/// A mini terminal in the theme's own colours (prompt, a coloured `ls`, cursor) with a palette
/// strip along the bottom, and the theme's name under it. Selected: accent ring, check badge, bold name.
struct ThemeCard: View {
    let theme: ThemeFile
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                terminal
                    .overlay {
                        if selected {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(Color.accentColor, lineWidth: 2)
                                .padding(-4)
                        }
                    }
                Text(theme.name)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.top, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(theme.name)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var terminal: some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        return ZStack(alignment: .topLeading) {
            Color(nsColor: theme.background)
            Text(preview)
                .font(.system(size: 9.5, design: .monospaced))
                .lineSpacing(1.5)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
            VStack {
                Spacer()
                HStack(spacing: 0) {
                    ForEach(1..<7) { Color(nsColor: theme.palette[$0]) }
                }
                .frame(height: 5)
            }
            if selected {
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 15, height: 15)
                    .background(Color.accentColor, in: .circle)
                    .shadow(color: .black.opacity(0.4), radius: 1.5, y: 1)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
                    .padding(5)
            }
        }
        .frame(height: 70)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.13), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
    }

    /// `❯ ls`, then src and docs in blue and magenta and a dim file, then a prompt and a cursor.
    private var preview: AttributedString {
        let dim = theme.foreground.withAlphaComponent(0.7)
        let segments: [(String, NSColor)] = [
            ("❯", theme.palette[2]), (" ls\n", theme.foreground),
            ("src", theme.palette[4]), (" ", theme.foreground), ("docs", theme.palette[5]), (" ", theme.foreground),
            ("a.md", dim), ("\n", theme.foreground),
            ("❯", theme.palette[2]), (" ", theme.foreground), ("█", theme.foreground.withAlphaComponent(0.8)),
        ]
        var text = AttributedString()
        for (string, colour) in segments {
            var part = AttributedString(string)
            part.foregroundColor = Color(nsColor: colour)
            text += part
        }
        return text
    }
}
