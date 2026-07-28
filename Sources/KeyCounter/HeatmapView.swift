import Cocoa

final class KeyboardView: NSView {
    private var counts: [UInt16: Int] = [:]
    private var percentileMax: Int = 1

    private static let viridis: [(r: CGFloat, g: CGFloat, b: CGFloat)] = [
        ( 68/255,   1/255,  84/255),
        ( 59/255,  82/255, 139/255),
        ( 33/255, 145/255, 140/255),
        ( 94/255, 201/255,  98/255),
        (253/255, 231/255,  37/255),
    ]

    func update(counts: [UInt16: Int]) {
        self.counts = counts

        // 95th percentile clamp so outliers don't wash out the gradient.
        let nonZero = counts.values.filter { $0 > 0 }.sorted()
        if nonZero.isEmpty {
            percentileMax = 1
        } else {
            let i = min(Int(Double(nonZero.count) * 0.95), nonZero.count - 1)
            percentileMax = max(nonZero[i], 1)
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        NSColor.darkGray.setFill()
        bounds.fill()

        guard let context = NSGraphicsContext.current else { return }
        context.saveGraphicsState()
        defer { context.restoreGraphicsState() }
        // The layout is authored at a fixed size; scale it to fit the window.
        fitCanvasTransform().concat()

        let para = NSMutableParagraphStyle()
        para.alignment = .center

        for key in KeyboardLayout.keys {
            let path = NSBezierPath(roundedRect: key.frame, xRadius: 3, yRadius: 3)
            let count = counts[key.code] ?? 0
            let fill = color(for: count)

            fill.setFill()
            path.fill()
            NSColor.black.setStroke()
            path.lineWidth = 1
            path.stroke()

            // Dark viridis tones need light text; the pale end needs dark text.
            let ink: NSColor = fill.perceivedBrightness < 0.55 ? .white : .black
            let labelAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: ink,
                .paragraphStyle: para,
            ]
            let countAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 8),
                .foregroundColor: ink.withAlphaComponent(0.7),
                .paragraphStyle: para,
            ]

            let labelH: CGFloat = 18
            let countH: CGFloat = 12
            let centerY = key.frame.minY + (key.frame.height - (labelH + countH)) / 2

            let labelRect = NSRect(x: key.frame.minX, y: centerY + countH,
                                   width: key.frame.width, height: labelH)
            key.label.draw(in: labelRect, withAttributes: labelAttrs)

            if count > 0 {
                let countRect = NSRect(x: key.frame.minX, y: centerY,
                                       width: key.frame.width, height: countH)
                "\(count)".draw(in: countRect, withAttributes: countAttrs)
            }
        }
    }

    /// Uniform scale + centring that maps `KeyboardLayout.canvasSize` onto `bounds`.
    private func fitCanvasTransform() -> NSAffineTransform {
        let canvas = KeyboardLayout.canvasSize
        let transform = NSAffineTransform()
        guard canvas.width > 0, canvas.height > 0 else { return transform }
        let scale = min(bounds.width / canvas.width, bounds.height / canvas.height)
        transform.translateX(by: (bounds.width - canvas.width * scale) / 2,
                             yBy: (bounds.height - canvas.height * scale) / 2)
        transform.scale(by: scale)
        return transform
    }

    private func color(for count: Int) -> NSColor {
        if count == 0 { return .white }
        let clamped = min(count, percentileMax)
        let ratio = min(log(Double(clamped) + 1) / log(Double(percentileMax) + 1), 1.0)

        let stops = Self.viridis
        let scaled = CGFloat(ratio) * CGFloat(stops.count - 1)
        let i = min(Int(scaled.rounded(.down)), stops.count - 1)
        let t = scaled - CGFloat(i)
        let c1 = stops[i]
        let c2 = stops[min(i + 1, stops.count - 1)]
        return NSColor(
            red:   c1.r + (c2.r - c1.r) * t,
            green: c1.g + (c2.g - c1.g) * t,
            blue:  c1.b + (c2.b - c1.b) * t,
            alpha: 1.0
        )
    }
}

private extension NSColor {
    // Rec. 601 luma; good enough to pick between black and white ink.
    var perceivedBrightness: CGFloat {
        guard let rgb = usingColorSpace(.sRGB) else { return 1 }
        return 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
    }
}
