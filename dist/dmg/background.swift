// Draws the DMG install window background: swift background.swift <out-dir>
// Writes background.png (660x420) and background@2x.png; release.yml's dmg step
// combines them into background.tiff. The icon positions in dmg-settings.py
// must agree with the arrow drawn here (app at x 180, Applications at x 480, y 226).
import AppKit

let size = NSSize(width: 660, height: 420)
let out = CommandLine.arguments[1]

func draw(scale: CGFloat, to path: String) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Flipped drawing: y down, as Finder places icons.
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.translateBy(x: 0, y: size.height)
    ctx.scaleBy(x: 1, y: -1)

    NSColor(srgbRed: 0.965, green: 0.961, blue: 0.953, alpha: 1).setFill()
    NSRect(origin: .zero, size: size).fill()

    // Card.
    let card = NSRect(x: 36, y: 30, width: 588, height: 306)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 14,
                  color: NSColor.black.withAlphaComponent(0.08).cgColor)
    NSColor.white.setFill()
    NSBezierPath(roundedRect: card, xRadius: 18, yRadius: 18).fill()
    ctx.restoreGState()
    NSColor.black.withAlphaComponent(0.08).setStroke()
    let border = NSBezierPath(roundedRect: card.insetBy(dx: 0.5, dy: 0.5), xRadius: 18, yRadius: 18)
    border.lineWidth = 1
    border.stroke()

    func text(_ string: String, y: CGFloat, size fontSize: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: weight),
            .foregroundColor: color, .paragraphStyle: para,
        ]
        let str = NSAttributedString(string: string, attributes: attrs)
        // Text draws unflipped; flip locally around its line.
        ctx.saveGState()
        ctx.translateBy(x: 0, y: y + fontSize)
        ctx.scaleBy(x: 1, y: -1)
        str.draw(in: NSRect(x: 0, y: 0, width: size.width, height: fontSize * 1.4))
        ctx.restoreGState()
    }
    text("Termi", y: 62, size: 20, weight: .bold, color: NSColor(white: 0.1, alpha: 1))
    text("Drag Termi onto Applications to install it", y: 96, size: 12, weight: .regular,
         color: NSColor(white: 0.4, alpha: 1))

    // Arrow from the app icon to Applications.
    let accent = NSColor(srgbRed: 0.04, green: 0.52, blue: 1.0, alpha: 1)
    accent.setStroke()
    accent.setFill()
    let line = NSBezierPath()
    line.move(to: NSPoint(x: 264, y: 226))
    line.line(to: NSPoint(x: 382, y: 226))
    line.lineWidth = 3
    line.lineCapStyle = .round
    line.stroke()
    let head = NSBezierPath()
    head.move(to: NSPoint(x: 398, y: 226))
    head.line(to: NSPoint(x: 380, y: 216))
    head.line(to: NSPoint(x: 380, y: 236))
    head.close()
    head.fill()

    text("Not notarized: if macOS blocks the first open, choose Open Anyway in", y: 356, size: 11,
         weight: .regular, color: NSColor(white: 0.55, alpha: 1))
    text("System Settings > Privacy & Security", y: 372, size: 11, weight: .regular,
         color: NSColor(white: 0.55, alpha: 1))

    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

draw(scale: 1, to: "\(out)/background.png")
draw(scale: 2, to: "\(out)/background@2x.png")
