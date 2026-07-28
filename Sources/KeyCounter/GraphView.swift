import Cocoa

final class GraphView: NSView {
    struct Bar {
        let label: String
        let value: Int
    }

    private var bars: [Bar] = []
    private var title: String = ""

    func update(bars: [Bar], title: String) {
        self.bars = bars
        self.title = title
        needsDisplay = true
    }

    private static let padding = NSEdgeInsets(top: 30, left: 50, bottom: 40, right: 20)

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        NSColor.darkGray.setFill()
        bounds.fill()

        guard !bars.isEmpty else { return }

        let padding = Self.padding
        let plotRect = NSRect(
            x: bounds.minX + padding.left,
            y: bounds.minY + padding.bottom,
            width: bounds.width - padding.left - padding.right,
            height: bounds.height - padding.top - padding.bottom
        )

        let maxValue = max(bars.map { $0.value }.max() ?? 1, 1)
        let niceMax = niceCeiling(Double(maxValue))

        drawTitle(in: bounds, top: padding.top)
        drawGrid(in: plotRect, maxValue: niceMax)
        drawBars(in: plotRect, maxValue: niceMax)
        drawAxes(in: plotRect)
    }

    private func drawTitle(in rect: NSRect, top: CGFloat) {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 13),
            .foregroundColor: NSColor.white,
            .paragraphStyle: para,
        ]
        let titleRect = NSRect(x: rect.minX, y: rect.maxY - top + 6,
                               width: rect.width, height: 20)
        title.draw(in: titleRect, withAttributes: attrs)
    }

    private func drawGrid(in plot: NSRect, maxValue: Double) {
        let para = NSMutableParagraphStyle()
        para.alignment = .right
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9),
            .foregroundColor: NSColor.lightGray,
            .paragraphStyle: para,
        ]

        let lineColor = NSColor.white.withAlphaComponent(0.12)
        lineColor.setStroke()

        let steps = 4
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let y = plot.minY + plot.height * t
            let path = NSBezierPath()
            path.move(to: NSPoint(x: plot.minX, y: y))
            path.line(to: NSPoint(x: plot.maxX, y: y))
            path.lineWidth = 1
            path.stroke()

            let value = Int((maxValue * Double(t)).rounded())
            let labelRect = NSRect(x: plot.minX - Self.padding.left + 4, y: y - 6,
                                   width: Self.padding.left - 8, height: 12)
            "\(value)".draw(in: labelRect, withAttributes: labelAttrs)
        }
    }

    private func drawBars(in plot: NSRect, maxValue: Double) {
        let count = CGFloat(bars.count)
        let slot = plot.width / count
        let barWidth = max(slot * 0.7, 2)

        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9),
            .foregroundColor: NSColor.lightGray,
            .paragraphStyle: para,
        ]

        let fill = NSColor(red: 94/255, green: 201/255, blue: 98/255, alpha: 1.0)

        // Draw every Nth label so they never overlap at the current width.
        let minLabelWidth: CGFloat = 26
        let labelStride = max(1, Int((minLabelWidth / max(slot, 1)).rounded(.up)))

        for (i, bar) in bars.enumerated() {
            let x = plot.minX + slot * CGFloat(i) + (slot - barWidth) / 2
            let h = maxValue > 0 ? plot.height * CGFloat(Double(bar.value) / maxValue) : 0
            let rect = NSRect(x: x, y: plot.minY, width: barWidth, height: h)
            fill.setFill()
            NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2).fill()

            let labelRect = NSRect(x: plot.minX + slot * CGFloat(i),
                                   y: plot.minY - 16,
                                   width: slot, height: 12)
            if i % labelStride == 0 {
                bar.label.draw(in: labelRect, withAttributes: labelAttrs)
            }
        }
    }

    private func drawAxes(in plot: NSRect) {
        NSColor.white.withAlphaComponent(0.4).setStroke()
        let axis = NSBezierPath()
        axis.move(to: NSPoint(x: plot.minX, y: plot.minY))
        axis.line(to: NSPoint(x: plot.maxX, y: plot.minY))
        axis.move(to: NSPoint(x: plot.minX, y: plot.minY))
        axis.line(to: NSPoint(x: plot.minX, y: plot.maxY))
        axis.lineWidth = 1
        axis.stroke()
    }

    // Round up to a "nice" axis maximum so labels are readable.
    private func niceCeiling(_ value: Double) -> Double {
        guard value > 0 else { return 1 }
        let exp = floor(log10(value))
        let base = pow(10, exp)
        let frac = value / base
        let nice: Double
        switch frac {
        case ..<1.5: nice = 1.5
        case ..<2:   nice = 2
        case ..<2.5: nice = 2.5
        case ..<5:   nice = 5
        default:     nice = 10
        }
        return nice * base
    }
}
