import AppKit
import QuartzCore

/// Menu bar readout: small spinning fan icon on the left, temperature over exact RPM on the right.
final class MenuBarView: NSView {
    private let iconView = NSImageView()
    private let tempLabel = NSTextField(labelWithString: "--°C")
    private let rpmLabel = NSTextField(labelWithString: "----")
    private let tempFont = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
    private let rpmFont = NSFont.monospacedDigitSystemFont(ofSize: 10.0, weight: .regular)
    private var spinTimer: Timer?
    private var angleDegrees: CGFloat = 0
    var onWidthChange: ((CGFloat) -> Void)?

    static let textX: CGFloat = 20
    static let rightPad: CGFloat = 4
    static let initialWidth: CGFloat = 56

    override init(frame: NSRect) {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.initialWidth, height: NSStatusBar.system.thickness))
        setup()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    deinit {
        spinTimer?.invalidate()
    }

    private static let iconSize: CGFloat = 15

    private func setup() {
        let h = bounds.height
        let iconSize = Self.iconSize
        iconView.frame = NSRect(x: 2, y: (h - iconSize) / 2, width: iconSize, height: iconSize)
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = Self.drawFanIcon(size: iconSize, angleDegrees: 0)
        addSubview(iconView)

        let textX = Self.textX
        let textW = Self.initialWidth - textX - 1
        let lineH: CGFloat = 10
        let topY: CGFloat = max(1, (h - lineH * 2 - 1) / 2)

        for (label, font, color, y) in [
            (tempLabel, tempFont, NSColor.labelColor, topY + lineH + 1),
            (rpmLabel, rpmFont, NSColor.secondaryLabelColor, topY)
        ] as [(NSTextField, NSFont, NSColor, CGFloat)] {
            label.font = font
            label.textColor = color
            label.alignment = .left
            label.lineBreakMode = .byTruncatingTail
            label.drawsBackground = false
            label.isBezeled = false
            label.isEditable = false
            label.isSelectable = false
            label.frame = NSRect(x: textX, y: y, width: textW, height: lineH)
            addSubview(label)
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            startSpinning()
        } else {
            spinTimer?.invalidate()
            spinTimer = nil
        }
    }

    func startSpinning() {
        guard spinTimer == nil else { return }
        // 25 fps, 50 steps per turn, 2 seconds per revolution.
        let timer = Timer(timeInterval: 1.0 / 25.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.angleDegrees -= 360.0 / 50.0
            if self.angleDegrees <= -360 { self.angleDegrees += 360 }
            self.iconView.image = Self.drawFanIcon(size: Self.iconSize, angleDegrees: self.angleDegrees)
        }
        RunLoop.main.add(timer, forMode: .common)
        spinTimer = timer
    }

    @discardableResult
    func update(temp: Double, rpm: Double) -> CGFloat {
        let t = String(format: "%.0f°C", temp)
        let r = String(format: "%.0f", rpm.rounded())
        tempLabel.stringValue = t
        rpmLabel.stringValue = r

        // cellSize reflects what NSTextFieldCell actually draws, including its inner padding
        let measureBounds = NSRect(x: 0, y: 0, width: 500, height: frame.height)
        let tw = tempLabel.cell?.cellSize(forBounds: measureBounds).width ?? tempLabel.intrinsicContentSize.width
        let rw = rpmLabel.cell?.cellSize(forBounds: measureBounds).width ?? rpmLabel.intrinsicContentSize.width
        let needed = ceil(Self.textX + max(tw, rw) + Self.rightPad)
        if abs(needed - frame.width) > 0.5 {
            setFrameSize(NSSize(width: needed, height: frame.height))
            let labelW = needed - Self.textX - 1
            tempLabel.frame.size.width = labelW
            rpmLabel.frame.size.width = labelW
            onWidthChange?(needed)
        }
        return needed
    }

    static func drawFanIcon(size: CGFloat, angleDegrees: CGFloat) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size))
        img.isTemplate = true
        img.lockFocus()
        NSColor.labelColor.setFill()
        let c = NSPoint(x: size / 2, y: size / 2)
        let r = size * 0.46
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.translateBy(x: c.x, y: c.y)
            ctx.rotate(by: angleDegrees * .pi / 180)
            ctx.translateBy(x: -c.x, y: -c.y)
        }
        func pt(_ radius: CGFloat, _ angle: CGFloat) -> NSPoint {
            NSPoint(x: c.x + cos(angle) * radius, y: c.y + sin(angle) * radius)
        }
        for i in 0..<3 {
            let a = CGFloat(i) * .pi * 2 / 3 - .pi / 2
            let blade = NSBezierPath()
            blade.move(to: pt(r * 0.16, a))
            blade.curve(to: pt(r * 0.98, a + 0.5),
                        controlPoint1: pt(r * 0.42, a - 0.18),
                        controlPoint2: pt(r * 0.95, a + 0.12))
            blade.curve(to: pt(r * 0.30, a + 0.95),
                        controlPoint1: pt(r * 0.86, a + 0.9),
                        controlPoint2: pt(r * 0.5, a + 0.88))
            blade.close()
            blade.fill()
        }
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.setBlendMode(.clear)
            let hub = NSBezierPath(ovalIn: NSRect(x: c.x - r * 0.17, y: c.y - r * 0.17,
                                                  width: r * 0.34, height: r * 0.34))
            hub.fill()
            ctx.setBlendMode(.normal)
        }
        img.unlockFocus()
        return img
    }
}
