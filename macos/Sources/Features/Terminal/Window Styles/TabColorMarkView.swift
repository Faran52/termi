import AppKit

/// A tab's colour as a small filled circle in the tab's accessory view. macOS draws the
/// accessory view at full strength on tabs that aren't selected, unlike their titles, so
/// this keeps every tab's colour vivid. Hidden when the tab has no colour.
final class TabColorMarkView: NSView {
    static let diameter: CGFloat = 8

    var color: NSColor? {
        didSet {
            isHidden = color == nil
            needsDisplay = true
        }
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.diameter, height: Self.diameter))
        translatesAutoresizingMaskIntoConstraints = false
        isHidden = true
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.diameter, height: Self.diameter)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let color else { return }
        let side = min(bounds.width, bounds.height)
        let rect = NSRect(x: bounds.midX - side / 2, y: bounds.midY - side / 2, width: side, height: side)
        color.setFill()
        NSBezierPath(ovalIn: rect).fill()
    }
}
