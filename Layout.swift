import CoreGraphics

struct KeyRect {
    let code: UInt16
    let label: String
    let frame: CGRect
}

enum KeyboardLayout {
    static let unit: CGFloat = 45
    static let spacing: CGFloat = 5
    static let padding: CGFloat = 10

    static let keys: [KeyRect] = build()

    static let labels: [UInt16: String] = Dictionary(
        uniqueKeysWithValues: keys.map { ($0.code, $0.label) }
    )

    static let canvasSize: CGSize = {
        let maxX = keys.map { $0.frame.maxX }.max() ?? 0
        let maxY = keys.map { $0.frame.maxY }.max() ?? 0
        return CGSize(width: maxX + padding, height: maxY + padding)
    }()

    private static func build() -> [KeyRect] {
        let step = unit + spacing
        let baseX = padding
        let baseY = padding
        var keys: [KeyRect] = []

        func add(_ code: UInt16, _ label: String,
                 x: CGFloat, y: CGFloat,
                 w: CGFloat = 1, h: CGFloat = 1,
                 width: CGFloat? = nil, height: CGFloat? = nil) {
            let fw = width ?? w * unit
            let fh = height ?? h * unit
            keys.append(KeyRect(code: code, label: label,
                                frame: CGRect(x: x, y: y, width: fw, height: fh)))
        }

        // Helper for a uniformly-spaced row of single-unit keys starting at originX.
        func placeRow(originX: CGFloat, y: CGFloat, _ items: [(UInt16, String)]) {
            for (i, item) in items.enumerated() {
                add(item.0, item.1, x: originX + CGFloat(i) * step, y: y)
            }
        }

        // ---------- main alphanumeric block ----------

        // Function row (slightly shorter keys)
        add(53, "Esc", x: baseX, y: baseY + step * 5, h: 0.7)
        let fnRow: [(UInt16, String)] = [
            (122, "F1"), (120, "F2"), (99, "F3"), (118, "F4"),
            (96, "F5"), (97, "F6"), (98, "F7"), (100, "F8"),
            (101, "F9"), (109, "F10"), (103, "F11"), (111, "F12"),
        ]
        for (i, item) in fnRow.enumerated() {
            let x = baseX + step * (CGFloat(i) + 1.5)
            add(item.0, item.1, x: x, y: baseY + step * 5, w: 0.9, h: 0.7)
        }

        // Number row
        let numRow: [(UInt16, String)] = [
            (50, "`"), (18, "1"), (19, "2"), (20, "3"), (21, "4"), (22, "6"), (23, "5"),
            (26, "7"), (28, "8"), (25, "9"), (29, "0"), (27, "-"), (24, "="),
        ]
        placeRow(originX: baseX, y: baseY + step * 4, numRow)
        add(51, "Del",
            x: baseX + CGFloat(numRow.count) * step, y: baseY + step * 4, w: 1.5)

        // QWERTY row
        add(48, "Tab", x: baseX, y: baseY + step * 3, w: 1.5)
        let qRow: [(UInt16, String)] = [
            (12, "Q"), (13, "W"), (14, "E"), (15, "R"), (17, "T"), (16, "Y"),
            (32, "U"), (34, "I"), (31, "O"), (35, "P"), (33, "["), (30, "]"), (42, "\\"),
        ]
        placeRow(originX: baseX + 1.5 * unit + spacing, y: baseY + step * 3, qRow)

        // ASDF row
        add(57, "Caps", x: baseX, y: baseY + step * 2, w: 1.8)
        let aRow: [(UInt16, String)] = [
            (0, "A"), (1, "S"), (2, "D"), (3, "F"), (5, "G"), (4, "H"),
            (38, "J"), (40, "K"), (37, "L"), (41, ";"), (39, "'"),
        ]
        placeRow(originX: baseX + 1.8 * unit + spacing, y: baseY + step * 2, aRow)
        add(36, "Return",
            x: baseX + 1.8 * unit + spacing + CGFloat(aRow.count) * step,
            y: baseY + step * 2, w: 2.2)

        // ZXCV row
        add(56, "Shift", x: baseX, y: baseY + step, w: 2.3)
        let zRow: [(UInt16, String)] = [
            (6, "Z"), (7, "X"), (8, "C"), (9, "V"), (11, "B"),
            (45, "N"), (46, "M"), (43, ","), (47, "."), (44, "/"),
        ]
        placeRow(originX: baseX + 2.3 * unit + spacing, y: baseY + step, zRow)

        // Bottom modifier row
        add(63, "Fn",   x: baseX,            y: baseY)
        add(59, "Ctrl", x: baseX + step,     y: baseY)
        add(58, "Opt",  x: baseX + step * 2, y: baseY)
        add(55, "Cmd",  x: baseX + step * 3, y: baseY, w: 1.2)
        add(49, "Space", x: baseX + step * 4 + unit * 0.2, y: baseY, w: 4)
        add(54, "Cmd",  x: baseX + step * 8 + unit * 0.2, y: baseY, w: 1.2)
        add(61, "Opt",  x: baseX + step * 9 + unit * 0.4, y: baseY)
        add(62, "Ctrl", x: baseX + step * 10 + unit * 0.4, y: baseY)

        // ---------- arrow cluster ----------
        let arrowX = baseX + step * 12
        add(126, "↑", x: arrowX + step,     y: baseY + step, w: 0.8, h: 0.8)
        add(123, "←", x: arrowX,            y: baseY,        w: 0.8, h: 0.8)
        add(125, "↓", x: arrowX + step,     y: baseY,        w: 0.8, h: 0.8)
        add(124, "→", x: arrowX + step * 2, y: baseY,        w: 0.8, h: 0.8)

        // ---------- PrtSc / nav cluster ----------
        let navX = arrowX + step * 4
        add(105, "PrtSc", x: navX,            y: baseY + step * 5, w: 0.9, h: 0.7)
        add(107, "ScrLk", x: navX + step,     y: baseY + step * 5, w: 0.9, h: 0.7)
        add(113, "Pause", x: navX + step * 2, y: baseY + step * 5, w: 0.9, h: 0.7)

        let navY = baseY + step * 2
        add(114, "Ins",  x: navX,            y: navY + step, w: 0.9, h: 0.9)
        add(115, "Home", x: navX + step,     y: navY + step, w: 0.9, h: 0.9)
        add(116, "PgUp", x: navX + step * 2, y: navY + step, w: 0.9, h: 0.9)
        add(117, "Del",  x: navX,            y: navY,        w: 0.9, h: 0.9)
        add(119, "End",  x: navX + step,     y: navY,        w: 0.9, h: 0.9)
        add(121, "PgDn", x: navX + step * 2, y: navY,        w: 0.9, h: 0.9)

        // ---------- numpad ----------
        let padX = navX + step * 4
        let padY = baseY
        let tallH = step + unit * 0.9   // 2-row tall keys (+, Enter)
        let zeroW = unit * 0.9 * 2 + spacing

        add(71, "Num", x: padX,            y: padY + step * 4, w: 0.9, h: 0.9)
        add(75, "/",   x: padX + step,     y: padY + step * 4, w: 0.9, h: 0.9)
        add(67, "*",   x: padX + step * 2, y: padY + step * 4, w: 0.9, h: 0.9)
        add(78, "-",   x: padX + step * 3, y: padY + step * 4, w: 0.9, h: 0.9)

        add(89, "7", x: padX,            y: padY + step * 3, w: 0.9, h: 0.9)
        add(91, "8", x: padX + step,     y: padY + step * 3, w: 0.9, h: 0.9)
        add(92, "9", x: padX + step * 2, y: padY + step * 3, w: 0.9, h: 0.9)

        add(86, "4", x: padX,            y: padY + step * 2, w: 0.9, h: 0.9)
        add(87, "5", x: padX + step,     y: padY + step * 2, w: 0.9, h: 0.9)
        add(88, "6", x: padX + step * 2, y: padY + step * 2, w: 0.9, h: 0.9)
        add(69, "+", x: padX + step * 3, y: padY + step * 2, w: 0.9, height: tallH)

        add(83, "1", x: padX,            y: padY + step, w: 0.9, h: 0.9)
        add(84, "2", x: padX + step,     y: padY + step, w: 0.9, h: 0.9)
        add(85, "3", x: padX + step * 2, y: padY + step, w: 0.9, h: 0.9)
        add(76, "Ent", x: padX + step * 3, y: padY, w: 0.9, height: tallH)

        add(82, "0", x: padX,            y: padY, h: 0.9, width: zeroW)
        add(65, ".", x: padX + step * 2, y: padY, w: 0.9, h: 0.9)

        return keys
    }
}
