import AppKit
import SwiftUI

/// A few terminal lines in the chosen font, size and line height, in the current theme's colours.
/// With `showsWindow` they sit in a small window over a wallpaper, which shows the opacity,
/// padding and cursor shape too.
struct TerminalPreview: View {
    let model: SettingsModel
    var showsWindow = false

    var body: some View {
        let size = showsWindow ? 11 : model.double("font-size", default: 13)
        let theme = ThemeChoice(model.string("theme")).current
        let palette = theme?.palette ?? []
        let colour = { (index: Int, fallback: Color) in
            palette.indices.contains(index) ? Color(nsColor: palette[index]) : fallback
        }
        let foreground = theme.map { Color(nsColor: $0.foreground) } ?? Color(white: 0.9)
        let background = theme.map { Color(nsColor: $0.background) } ?? Color(red: 0.05, green: 0.07, blue: 0.09)
        let lines = VStack(alignment: .leading, spacing: size * model.lineHeightPercent / 100 + size * 0.35) {
            HStack(spacing: size * 0.6) {
                Text(NSUserName()).foregroundStyle(colour(2, .green))
                Text("~/Projects/termi").foregroundStyle(colour(4, .blue))
                Text("main").foregroundStyle(colour(5, .purple))
            }
            Text("❯ git status")
            Text("On branch main, nothing to commit").foregroundStyle(colour(8, .gray))
            if showsWindow {
                HStack(spacing: size * 0.6) {
                    Text("❯")
                    cursor(size: size)
                }
            }
        }
        .font(font(size: size))
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity, alignment: .leading)

        if showsWindow {
            window(lines, background: background)
        } else {
            lines
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(background, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.5))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Font preview")
        }
    }

    private func window(_ lines: some View, background: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        let blurred = model.bool("background-blur", default: false)
        let opacity = model.double("background-opacity", default: 1)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0).frame(width: 7, height: 7) }
            }
            .padding(8)
            lines
                .padding(.horizontal, 2 + model.double("window-padding-x", default: 2))
                .padding(.vertical, model.double("window-padding-y", default: 2))
        }
        .padding(.bottom, 6)
        .background(background.opacity(opacity), in: shape)
        .background(blurred && opacity < 1 ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.clear), in: shape)
        .overlay(shape.strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
        .padding(.horizontal, 60)
        .padding(.vertical, 18)
        .background {
            LinearGradient(colors: [.indigo, .purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
                .opacity(0.75)
        }
        .clipShape(.rect(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Window preview")
    }

    @ViewBuilder private func cursor(size: Double) -> some View {
        let width = size * 0.6
        let height = size * 1.25
        switch model.raw("cursor-style") ?? "block" {
        case "bar": Rectangle().frame(width: 1.5, height: height)
        case "underline": Rectangle().frame(width: width, height: 1.5).frame(height: height, alignment: .bottom)
        case "block_hollow": Rectangle().strokeBorder(lineWidth: 1).frame(width: width, height: height)
        default: Rectangle().frame(width: width, height: height)
        }
    }

    /// The chosen family if it is installed, else the system monospaced font (JetBrains Mono,
    /// the default, is built into the engine rather than installed).
    private func font(size: Double) -> Font {
        if let family = model.string("font-family"),
           NSFontManager.shared.availableMembers(ofFontFamily: family) != nil {
            return .custom(family, size: size)
        }
        return .system(size: size, design: .monospaced)
    }
}
