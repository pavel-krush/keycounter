import Cocoa
import Foundation

// Structure to define a key's visual representation
struct KeyRect {
    let keyCode: UInt16
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
    let label: String
}

// Structure to hold daily statistics
struct DailyData: Codable {
    var totalKeys: Int
    var keyCounts: [String: Int] // String keys for JSON serialization

    init(totalKeys: Int = 0, keyCounts: [UInt16: Int] = [:]) {
        self.totalKeys = totalKeys
        self.keyCounts = Dictionary(uniqueKeysWithValues: keyCounts.map { (String($0.key), $0.value) })
    }

    func getKeyCounts() -> [UInt16: Int] {
        return Dictionary(uniqueKeysWithValues:
            keyCounts.compactMap { key, value in
                guard let keyCode = UInt16(key) else { return nil }
                return (keyCode, value)
            }
        )
    }
}

// Custom view to draw the keyboard heatmap
class KeyboardView: NSView {
    var keyCounts: [UInt16: Int] = [:]
    var maxCount: Int = 1
    var percentileMax: Int = 1  // 95th percentile for color scaling

    private let keySize: CGFloat = 45
    private let keySpacing: CGFloat = 5
    private var keyRects: [KeyRect] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupKeyLayout()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupKeyLayout()
    }

    private func setupKeyLayout() {
        let baseX: CGFloat = 10
        let baseY: CGFloat = 10
        let step = keySize + keySpacing

        // Function key row at top
        keyRects.append(KeyRect(keyCode: 53, x: baseX, y: baseY + step * 5,
                               width: keySize, height: keySize * 0.7, label: "Esc"))
        let functionKeys: [(UInt16, String)] = [
            (122, "F1"), (120, "F2"), (99, "F3"), (118, "F4"), (96, "F5"), (97, "F6"),
            (98, "F7"), (100, "F8"), (101, "F9"), (109, "F10"), (103, "F11"), (111, "F12")
        ]
        for (index, key) in functionKeys.enumerated() {
            let xPos = baseX + step * (CGFloat(index) + 1.5)
            keyRects.append(KeyRect(keyCode: key.0, x: xPos, y: baseY + step * 5,
                                   width: keySize * 0.9, height: keySize * 0.7, label: key.1))
        }

        // Number row
        let numberRow: [(UInt16, String)] = [
            (50, "`"), (18, "1"), (19, "2"), (20, "3"), (21, "4"), (22, "6"), (23, "5"),
            (26, "7"), (28, "8"), (25, "9"), (29, "0"), (27, "-"), (24, "=")
        ]
        for (index, key) in numberRow.enumerated() {
            keyRects.append(KeyRect(keyCode: key.0, x: baseX + CGFloat(index) * step, y: baseY + step * 4,
                                   width: keySize, height: keySize, label: key.1))
        }
        keyRects.append(KeyRect(keyCode: 51, x: baseX + CGFloat(numberRow.count) * step, y: baseY + step * 4,
                               width: keySize * 1.5, height: keySize, label: "Del"))

        // Top letter row (QWERTY)
        let topRow: [(UInt16, String)] = [
            (12, "Q"), (13, "W"), (14, "E"), (15, "R"), (17, "T"), (16, "Y"),
            (32, "U"), (34, "I"), (31, "O"), (35, "P"), (33, "["), (30, "]"), (42, "\\")
        ]
        keyRects.append(KeyRect(keyCode: 48, x: baseX, y: baseY + step * 3,
                               width: keySize * 1.5, height: keySize, label: "Tab"))
        for (index, key) in topRow.enumerated() {
            keyRects.append(KeyRect(keyCode: key.0, x: baseX + keySize * 1.5 + keySpacing + CGFloat(index) * step,
                                   y: baseY + step * 3, width: keySize, height: keySize, label: key.1))
        }

        // Middle letter row (ASDFGH)
        let middleRow: [(UInt16, String)] = [
            (0, "A"), (1, "S"), (2, "D"), (3, "F"), (5, "G"), (4, "H"),
            (38, "J"), (40, "K"), (37, "L"), (41, ";"), (39, "'")
        ]
        keyRects.append(KeyRect(keyCode: 57, x: baseX, y: baseY + step * 2,
                               width: keySize * 1.8, height: keySize, label: "Caps"))
        for (index, key) in middleRow.enumerated() {
            keyRects.append(KeyRect(keyCode: key.0, x: baseX + keySize * 1.8 + keySpacing + CGFloat(index) * step,
                                   y: baseY + step * 2, width: keySize, height: keySize, label: key.1))
        }
        keyRects.append(KeyRect(keyCode: 36, x: baseX + keySize * 1.8 + keySpacing + CGFloat(middleRow.count) * step,
                               y: baseY + step * 2, width: keySize * 2.2, height: keySize, label: "Return"))

        // Bottom letter row (ZXCVBN)
        let bottomRow: [(UInt16, String)] = [
            (6, "Z"), (7, "X"), (8, "C"), (9, "V"), (11, "B"), (45, "N"),
            (46, "M"), (43, ","), (47, "."), (44, "/")
        ]
        keyRects.append(KeyRect(keyCode: 56, x: baseX, y: baseY + step,
                               width: keySize * 2.3, height: keySize, label: "Shift"))
        for (index, key) in bottomRow.enumerated() {
            keyRects.append(KeyRect(keyCode: key.0, x: baseX + keySize * 2.3 + keySpacing + CGFloat(index) * step,
                                   y: baseY + step, width: keySize, height: keySize, label: key.1))
        }

        // Bottom row (modifiers and space)
        keyRects.append(KeyRect(keyCode: 63, x: baseX, y: baseY,
                               width: keySize, height: keySize, label: "Fn"))
        keyRects.append(KeyRect(keyCode: 59, x: baseX + step, y: baseY,
                               width: keySize, height: keySize, label: "Ctrl"))
        keyRects.append(KeyRect(keyCode: 58, x: baseX + step * 2, y: baseY,
                               width: keySize, height: keySize, label: "Opt"))
        keyRects.append(KeyRect(keyCode: 55, x: baseX + step * 3, y: baseY,
                               width: keySize * 1.2, height: keySize, label: "Cmd"))
        keyRects.append(KeyRect(keyCode: 49, x: baseX + step * 4 + keySize * 0.2, y: baseY,
                               width: keySize * 4, height: keySize, label: "Space"))
        keyRects.append(KeyRect(keyCode: 54, x: baseX + step * 8 + keySize * 0.2, y: baseY,
                               width: keySize * 1.2, height: keySize, label: "Cmd"))
        keyRects.append(KeyRect(keyCode: 61, x: baseX + step * 9 + keySize * 0.4, y: baseY,
                               width: keySize, height: keySize, label: "Opt"))
        keyRects.append(KeyRect(keyCode: 62, x: baseX + step * 10 + keySize * 0.4, y: baseY,
                               width: keySize, height: keySize, label: "Ctrl"))

        // Arrow keys (smaller cluster on the right)
        let arrowBaseX = baseX + keySize * 12 + keySpacing * 12
        keyRects.append(KeyRect(keyCode: 126, x: arrowBaseX + step, y: baseY + step,
                               width: keySize * 0.8, height: keySize * 0.8, label: "↑"))
        keyRects.append(KeyRect(keyCode: 123, x: arrowBaseX, y: baseY,
                               width: keySize * 0.8, height: keySize * 0.8, label: "←"))
        keyRects.append(KeyRect(keyCode: 125, x: arrowBaseX + step, y: baseY,
                               width: keySize * 0.8, height: keySize * 0.8, label: "↓"))
        keyRects.append(KeyRect(keyCode: 124, x: arrowBaseX + step * 2, y: baseY,
                               width: keySize * 0.8, height: keySize * 0.8, label: "→"))

        // Special function keys (Print Screen, Scroll Lock, Pause/Break) above navigation cluster
        let specialBaseX = arrowBaseX + step * 4
        keyRects.append(KeyRect(keyCode: 105, x: specialBaseX, y: baseY + step * 5,
                               width: keySize * 0.9, height: keySize * 0.7, label: "PrtSc"))
        keyRects.append(KeyRect(keyCode: 107, x: specialBaseX + step, y: baseY + step * 5,
                               width: keySize * 0.9, height: keySize * 0.7, label: "ScrLk"))
        keyRects.append(KeyRect(keyCode: 113, x: specialBaseX + step * 2, y: baseY + step * 5,
                               width: keySize * 0.9, height: keySize * 0.7, label: "Pause"))

        // Navigation cluster (above arrow keys)
        let navBaseX = arrowBaseX + step * 4
        let navBaseY = baseY + step * 2
        // Top row: Insert, Home, Page Up
        keyRects.append(KeyRect(keyCode: 114, x: navBaseX, y: navBaseY + step,
                               width: keySize * 0.9, height: keySize * 0.9, label: "Ins"))
        keyRects.append(KeyRect(keyCode: 115, x: navBaseX + step, y: navBaseY + step,
                               width: keySize * 0.9, height: keySize * 0.9, label: "Home"))
        keyRects.append(KeyRect(keyCode: 116, x: navBaseX + step * 2, y: navBaseY + step,
                               width: keySize * 0.9, height: keySize * 0.9, label: "PgUp"))
        // Bottom row: Forward Delete, End, Page Down
        keyRects.append(KeyRect(keyCode: 117, x: navBaseX, y: navBaseY,
                               width: keySize * 0.9, height: keySize * 0.9, label: "Del"))
        keyRects.append(KeyRect(keyCode: 119, x: navBaseX + step, y: navBaseY,
                               width: keySize * 0.9, height: keySize * 0.9, label: "End"))
        keyRects.append(KeyRect(keyCode: 121, x: navBaseX + step * 2, y: navBaseY,
                               width: keySize * 0.9, height: keySize * 0.9, label: "PgDn"))

        // Numpad (to the right of navigation cluster)
        let numpadBaseX = navBaseX + step * 4
        let numpadBaseY = baseY
        // Top row: Num Lock, /, *, -
        keyRects.append(KeyRect(keyCode: 71, x: numpadBaseX, y: numpadBaseY + step * 4,
                               width: keySize * 0.9, height: keySize * 0.9, label: "Num"))
        keyRects.append(KeyRect(keyCode: 75, x: numpadBaseX + step, y: numpadBaseY + step * 4,
                               width: keySize * 0.9, height: keySize * 0.9, label: "/"))
        keyRects.append(KeyRect(keyCode: 67, x: numpadBaseX + step * 2, y: numpadBaseY + step * 4,
                               width: keySize * 0.9, height: keySize * 0.9, label: "*"))
        keyRects.append(KeyRect(keyCode: 78, x: numpadBaseX + step * 3, y: numpadBaseY + step * 4,
                               width: keySize * 0.9, height: keySize * 0.9, label: "-"))
        // Second row: 7, 8, 9, + (tall, bottom aligns with 6, top aligns with 9)
        keyRects.append(KeyRect(keyCode: 89, x: numpadBaseX, y: numpadBaseY + step * 3,
                               width: keySize * 0.9, height: keySize * 0.9, label: "7"))
        keyRects.append(KeyRect(keyCode: 91, x: numpadBaseX + step, y: numpadBaseY + step * 3,
                               width: keySize * 0.9, height: keySize * 0.9, label: "8"))
        keyRects.append(KeyRect(keyCode: 92, x: numpadBaseX + step * 2, y: numpadBaseY + step * 3,
                               width: keySize * 0.9, height: keySize * 0.9, label: "9"))
        keyRects.append(KeyRect(keyCode: 69, x: numpadBaseX + step * 3, y: numpadBaseY + step * 2,
                               width: keySize * 0.9, height: step + keySize * 0.9, label: "+"))
        // Third row: 4, 5, 6
        keyRects.append(KeyRect(keyCode: 86, x: numpadBaseX, y: numpadBaseY + step * 2,
                               width: keySize * 0.9, height: keySize * 0.9, label: "4"))
        keyRects.append(KeyRect(keyCode: 87, x: numpadBaseX + step, y: numpadBaseY + step * 2,
                               width: keySize * 0.9, height: keySize * 0.9, label: "5"))
        keyRects.append(KeyRect(keyCode: 88, x: numpadBaseX + step * 2, y: numpadBaseY + step * 2,
                               width: keySize * 0.9, height: keySize * 0.9, label: "6"))
        // Fourth row: 1, 2, 3, Enter (tall, bottom aligns with ., top aligns with 3)
        keyRects.append(KeyRect(keyCode: 83, x: numpadBaseX, y: numpadBaseY + step,
                               width: keySize * 0.9, height: keySize * 0.9, label: "1"))
        keyRects.append(KeyRect(keyCode: 84, x: numpadBaseX + step, y: numpadBaseY + step,
                               width: keySize * 0.9, height: keySize * 0.9, label: "2"))
        keyRects.append(KeyRect(keyCode: 85, x: numpadBaseX + step * 2, y: numpadBaseY + step,
                               width: keySize * 0.9, height: keySize * 0.9, label: "3"))
        keyRects.append(KeyRect(keyCode: 76, x: numpadBaseX + step * 3, y: numpadBaseY,
                               width: keySize * 0.9, height: step + keySize * 0.9, label: "Ent"))
        // Bottom row: 0 (wide), .
        keyRects.append(KeyRect(keyCode: 82, x: numpadBaseX, y: numpadBaseY,
                               width: keySize * 0.9 * 2 + keySpacing, height: keySize * 0.9, label: "0"))
        keyRects.append(KeyRect(keyCode: 65, x: numpadBaseX + step * 2, y: numpadBaseY,
                               width: keySize * 0.9, height: keySize * 0.9, label: "."))
    }

    func updateCounts(_ counts: [UInt16: Int]) {
        self.keyCounts = counts
        self.maxCount = max(counts.values.max() ?? 1, 1)

        // Calculate 95th percentile for color scaling (percentile clamping)
        let nonZeroCounts = counts.values.filter { $0 > 0 }.sorted()
        if !nonZeroCounts.isEmpty {
            let percentileIndex = Int(Double(nonZeroCounts.count) * 0.95)
            self.percentileMax = max(nonZeroCounts[min(percentileIndex, nonZeroCounts.count - 1)], 1)
        } else {
            self.percentileMax = 1
        }

        self.needsDisplay = true
    }

    private func colorForCount(_ count: Int) -> NSColor {
        if count == 0 {
            return NSColor.white
        }

        // Percentile clamping: use 95th percentile as max to prevent outliers from washing out colors
        // Any count above the percentile gets clamped to maximum color intensity
        let clampedCount = min(count, percentileMax)

        // Calculate intensity using logarithmic scale for better visual distribution
        let ratio = min(log(Double(clampedCount) + 1) / log(Double(percentileMax) + 1), 1.0)

        // Viridis colormap key points (RGB values normalized to 0-1)
        let viridisColors: [(r: CGFloat, g: CGFloat, b: CGFloat)] = [
            (68.0/255.0, 1.0/255.0, 84.0/255.0),      // 0.00 - dark purple
            (59.0/255.0, 82.0/255.0, 139.0/255.0),    // 0.25 - blue
            (33.0/255.0, 145.0/255.0, 140.0/255.0),   // 0.50 - teal
            (94.0/255.0, 201.0/255.0, 98.0/255.0),    // 0.75 - light green
            (253.0/255.0, 231.0/255.0, 37.0/255.0)    // 1.00 - bright yellow
        ]

        // Find the two colors to interpolate between
        let scaledRatio = ratio * CGFloat(viridisColors.count - 1)
        let index = Int(floor(scaledRatio))
        let t = scaledRatio - CGFloat(index)

        let color1 = viridisColors[min(index, viridisColors.count - 1)]
        let color2 = viridisColors[min(index + 1, viridisColors.count - 1)]

        // Linear interpolation between the two colors
        let red = color1.r + (color2.r - color1.r) * t
        let green = color1.g + (color2.g - color1.g) * t
        let blue = color1.b + (color2.b - color1.b) * t

        return NSColor(red: red, green: green, blue: blue, alpha: 1.0)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        // Background
        NSColor.darkGray.setFill()
        dirtyRect.fill()

        // Draw each key
        for keyRect in keyRects {
            let rect = NSRect(x: keyRect.x, y: keyRect.y, width: keyRect.width, height: keyRect.height)

            // Fill with heatmap color
            let count = keyCounts[keyRect.keyCode] ?? 0
            let fillColor = colorForCount(count)
            fillColor.setFill()

            let path = NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3)
            path.fill()

            // Draw border
            NSColor.black.setStroke()
            path.lineWidth = 1
            path.stroke()

            // Center label and count vertically as a group
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center

            let labelHeight: CGFloat = 18
            let countHeight: CGFloat = 12
            let totalHeight = labelHeight + countHeight
            let centerOffset = (keyRect.height - totalHeight) / 2

            // Draw label (centered, upper part)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.black,
                .paragraphStyle: paragraphStyle
            ]

            let labelRect = NSRect(x: keyRect.x, y: keyRect.y + centerOffset + countHeight,
                                 width: keyRect.width, height: labelHeight)
            keyRect.label.draw(in: labelRect, withAttributes: attrs)

            // Draw count if > 0 (centered, lower part)
            if count > 0 {
                let countAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 8),
                    .foregroundColor: NSColor.black.withAlphaComponent(0.7),
                    .paragraphStyle: paragraphStyle
                ]
                let countRect = NSRect(x: keyRect.x, y: keyRect.y + centerOffset,
                                     width: keyRect.width, height: countHeight)
                "\(count)".draw(in: countRect, withAttributes: countAttrs)
            }
        }
    }
}

class KeyCounter: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var keyCounts: [UInt16: Int] = [:] // Today's counts
    private var totalKeys: Int = 0 // Today's total
    private var currentDay: String = ""
    private var dailyStats: [String: DailyData] = [:] // Last 30 days of statistics
    private var eventTap: CFMachPort?
    private var window: NSWindow?
    private var keyboardView: KeyboardView?
    private var updateTimer: Timer?
    private var saveTimer: Timer?
    private var tapMonitorTimer: Timer?
    private var lastFlags: CGEventFlags = []
    private var isShuttingDown = false
    private var showAllTime: Bool = false // Toggle between today and all-time stats
    private var toggleButton: NSButton?
    private var pressedKeys: Set<UInt16> = [] // Track currently pressed keys to avoid counting repeats

    // Persistent storage configuration
    // Computed properties for proper file paths
    private var dataDirectory: URL {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("KeyCounter")
    }

    private var dataFile: String {
        return dataDirectory.appendingPathComponent("keycounter_data.json").path
    }

    private var dataFileTmp: String {
        return dataDirectory.appendingPathComponent("keycounter_data.json.tmp").path
    }

    // Key code to character mapping for common keys
    private let keyCodeMap: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2",
        20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8",
        29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 37: "L", 38: "J",
        39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
        48: "Tab", 49: "Space", 50: "`", 51: "Delete", 53: "Esc", 54: "Right Cmd",
        55: "Cmd", 56: "Shift", 57: "Caps Lock", 58: "Option", 59: "Control",
        60: "Right Shift", 61: "Right Option", 62: "Right Control", 63: "Fn",
        64: "F17", 65: "Keypad .", 67: "Keypad *", 69: "Keypad +", 71: "Keypad Clear",
        75: "Keypad /", 76: "Keypad Enter", 78: "Keypad -", 79: "F18", 80: "F19",
        81: "Keypad =", 82: "Keypad 0", 83: "Keypad 1", 84: "Keypad 2", 85: "Keypad 3",
        86: "Keypad 4", 87: "Keypad 5", 88: "Keypad 6", 89: "Keypad 7", 90: "F20",
        91: "Keypad 8", 92: "Keypad 9", 96: "F5", 97: "F6", 98: "F7", 99: "F3",
        100: "F8", 101: "F9", 103: "F11", 105: "F13", 106: "F16", 107: "F14",
        109: "F10", 111: "F12", 113: "F15", 114: "Help", 115: "Home", 116: "Page Up",
        117: "Forward Delete", 118: "F4", 119: "End", 120: "F2", 121: "Page Down",
        122: "F1", 123: "Left Arrow", 124: "Right Arrow", 125: "Down Arrow",
        126: "Up Arrow"
    ]

    override init() {
        super.init()
        currentDay = getCurrentDateString()
    }

    // MARK: - Daily Statistics Management

    private func getCurrentDateString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: Date())
    }

    private func checkAndHandleDayBoundary() {
        let today = getCurrentDateString()

        if today != currentDay {
            print("📅 Day boundary detected! Archiving \(currentDay) and starting \(today)")

            // Archive yesterday's data
            archiveCurrentDay()

            // Start fresh for new day
            currentDay = today
            keyCounts = [:]
            totalKeys = 0

            // Clean up old data
            cleanupOldData()

            // Update window title to show new day
            updateWindowTitle()
        }
    }

    private func archiveCurrentDay() {
        if !currentDay.isEmpty && (totalKeys > 0 || !keyCounts.isEmpty) {
            dailyStats[currentDay] = DailyData(totalKeys: totalKeys, keyCounts: keyCounts)
            print("✓ Archived \(totalKeys) keys for \(currentDay)")
        }
    }

    private func cleanupOldData() {
        let calendar = Calendar.current
        let cutoffDate = calendar.date(byAdding: .day, value: -30, to: Date())!
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let cutoffString = formatter.string(from: cutoffDate)

        var removedCount = 0
        for (dateString, _) in dailyStats {
            if dateString < cutoffString {
                dailyStats.removeValue(forKey: dateString)
                removedCount += 1
            }
        }

        if removedCount > 0 {
            print("🗑️  Cleaned up \(removedCount) day(s) older than 30 days")
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        loadCounters()
        setupWindow()
        setupEventTap()
        setupTapMonitor()
        setupSignalHandlers()
        setupUpdateTimer()
        setupSaveTimer()
        displayInitialMessage()
    }

    private func setupMenuBar() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        appMenu.addItem(NSMenuItem(title: "Quit KeyCounter", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        // File menu
        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "File")
        fileMenuItem.submenu = fileMenu

        fileMenu.addItem(NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))

        NSApplication.shared.mainMenu = mainMenu
    }

    private func setupWindow() {
        let windowWidth: CGFloat = 1220
        let windowHeight: CGFloat = 430 // Increased to accommodate button

        window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: windowWidth, height: windowHeight),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )

        window?.backgroundColor = NSColor.darkGray
        window?.delegate = self
        window?.isReleasedWhenClosed = false

        // Create container view
        let containerView = NSView(frame: NSRect(x: 0, y: 0, width: windowWidth, height: windowHeight))

        // Create keyboard view
        keyboardView = KeyboardView(frame: NSRect(x: 0, y: 0, width: windowWidth, height: 400))
        containerView.addSubview(keyboardView!)

        // Create toggle button
        toggleButton = NSButton(frame: NSRect(x: windowWidth - 130, y: 405, width: 120, height: 25))
        toggleButton?.title = "Show All Time"
        toggleButton?.bezelStyle = .rounded
        toggleButton?.target = self
        toggleButton?.action = #selector(toggleDisplayMode(_:))
        containerView.addSubview(toggleButton!)

        window?.contentView = containerView

        window?.center()
        window?.makeKeyAndOrderFront(nil)

        NSApp.activate(ignoringOtherApps: true)

        updateWindowTitle()
    }

    private func setupUpdateTimer() {
        // Update the view every 100ms for smooth real-time updates
        updateTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }

            if !self.showAllTime {
                // Showing today only - update with today's counts
                self.keyboardView?.updateCounts(self.keyCounts)
            } else {
                // Showing all-time - recalculate and update with aggregated counts
                let (allTimeCounts, _) = self.calculateAllTimeStats()
                self.keyboardView?.updateCounts(allTimeCounts)
            }

            self.updateWindowTitle()
        }
    }

    private func updateWindowTitle() {
        if showAllTime {
            let (_, allTimeTotal) = calculateAllTimeStats()
            window?.title = "KeyCounter - All Time - \(allTimeTotal) keys total"
        } else {
            window?.title = "KeyCounter - \(currentDay) - \(totalKeys) keys today"
        }
    }

    private func calculateAllTimeStats() -> ([UInt16: Int], Int) {
        var allTimeCounts: [UInt16: Int] = [:]
        var allTimeTotal = 0

        // Aggregate all historical data
        for (_, dayData) in dailyStats {
            allTimeTotal += dayData.totalKeys
            for (keyString, count) in dayData.keyCounts {
                if let keyCode = UInt16(keyString) {
                    allTimeCounts[keyCode, default: 0] += count
                }
            }
        }

        // Add today's data
        allTimeTotal += totalKeys
        for (keyCode, count) in keyCounts {
            allTimeCounts[keyCode, default: 0] += count
        }

        return (allTimeCounts, allTimeTotal)
    }

    @objc private func toggleDisplayMode(_ sender: NSButton) {
        showAllTime.toggle()

        if showAllTime {
            sender.title = "Show Today"
            let (allTimeCounts, _) = calculateAllTimeStats()
            keyboardView?.updateCounts(allTimeCounts)
        } else {
            sender.title = "Show All Time"
            keyboardView?.updateCounts(keyCounts)
        }

        updateWindowTitle()
    }

    private func setupSaveTimer() {
        // Auto-save every 60 seconds
        saveTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.atomicSaveCounters()
        }
    }

    private func displayInitialMessage() {
        print("========================================")
        print("    macOS Keyboard Event Counter")
        print("========================================")
        print("Current day: \(currentDay)")
        print("Today's keys: \(totalKeys)")
        print("Days in history: \(dailyStats.count)")
        print("Data directory: \(dataDirectory.path)")
        print("Press Cmd+W to hide window (Ctrl+C to quit)")
        print("========================================\n")
    }

    private func setupEventTap() {
        // Check for accessibility permissions
        let trusted = AXIsProcessTrusted()
        if !trusted {
            print("⚠️  WARNING: Accessibility permissions not granted!")
            print("Please enable Accessibility permissions for this app:")
            print("System Settings > Privacy & Security > Accessibility")
            print("\nAttempting to prompt for permissions...")

            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)

            print("\nPlease grant permission and restart the application.")
            exit(1)
        }

        // Create event tap for keyDown, keyUp, and flagsChanged events
        let eventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
                let keyCounter = Unmanaged<KeyCounter>.fromOpaque(refcon!).takeUnretainedValue()
                keyCounter.handleKeyEvent(event: event, type: type)
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("❌ Failed to create event tap!")
            exit(1)
        }

        eventTap = tap
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        print("✓ Event tap created successfully")
    }

    private func setupTapMonitor() {
        // Check event tap status every 2 seconds
        tapMonitorTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.checkAndRestoreEventTap()
        }
    }

    private func checkAndRestoreEventTap() {
        guard let tap = eventTap else { return }

        // Check if tap is still enabled
        if !CGEvent.tapIsEnabled(tap: tap) {
            print("⚠️  Event tap disabled! Attempting to restore...")

            // Try to re-enable the tap
            CGEvent.tapEnable(tap: tap, enable: true)

            // Verify it's enabled now
            if CGEvent.tapIsEnabled(tap: tap) {
                print("✓ Event tap successfully re-enabled")
            } else {
                print("❌ Failed to re-enable tap, recreating...")
                recreateEventTap()
            }
        }
    }

    private func recreateEventTap() {
        // Disable and cleanup old tap
        if let oldTap = eventTap {
            CGEvent.tapEnable(tap: oldTap, enable: false)
            // Note: CFMachPort doesn't need explicit cleanup in Swift
        }

        // Create new event tap
        let eventMask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue) | (1 << CGEventType.flagsChanged.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
                let keyCounter = Unmanaged<KeyCounter>.fromOpaque(refcon!).takeUnretainedValue()
                keyCounter.handleKeyEvent(event: event, type: type)
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("❌ Failed to recreate event tap!")
            return
        }

        eventTap = tap
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        print("✓ Event tap recreated successfully")
    }

    private func handleKeyEvent(event: CGEvent, type: CGEventType) {
        if type == .keyDown {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

            // Only count if this key is not already pressed (avoid counting key repeat)
            if !pressedKeys.contains(keyCode) {
                pressedKeys.insert(keyCode)
                keyCounts[keyCode, default: 0] += 1
                totalKeys += 1

                // Print live feedback every 100 keys
                if totalKeys % 100 == 0 {
                    print("Keys pressed: \(totalKeys)")
                }
            }
        } else if type == .keyUp {
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            pressedKeys.remove(keyCode)
        } else if type == .flagsChanged {
            // Handle modifier key presses
            let currentFlags = event.flags
            var keyCode: UInt16?

            // Check for Caps Lock toggle (either ON or OFF counts as a press)
            if currentFlags.contains(.maskAlphaShift) != lastFlags.contains(.maskAlphaShift) {
                // Caps Lock state changed (pressed)
                keyCode = 57
            } else {
                // For other modifiers, only count when pressed (not released)
                let newFlags = currentFlags.rawValue & ~lastFlags.rawValue

                if newFlags != 0 {
                    let actualKeyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

                    // Check for Fn key (special case)
                    if currentFlags.contains(.maskSecondaryFn) && !lastFlags.contains(.maskSecondaryFn) {
                        keyCode = 63
                    } else if currentFlags.contains(.maskControl) && !lastFlags.contains(.maskControl) {
                        // Control pressed - check actual keycode
                        keyCode = actualKeyCode
                    } else if currentFlags.contains(.maskShift) && !lastFlags.contains(.maskShift) {
                        // Shift pressed - check actual keycode
                        keyCode = actualKeyCode
                    } else if currentFlags.contains(.maskAlternate) && !lastFlags.contains(.maskAlternate) {
                        // Option pressed - check actual keycode
                        keyCode = actualKeyCode
                    } else if currentFlags.contains(.maskCommand) && !lastFlags.contains(.maskCommand) {
                        // Command pressed - check actual keycode
                        keyCode = actualKeyCode
                    }
                }
            }

            if let keyCode = keyCode {
                // Only count if this modifier key is not already pressed
                if !pressedKeys.contains(keyCode) {
                    pressedKeys.insert(keyCode)
                    keyCounts[keyCode, default: 0] += 1
                    totalKeys += 1

                    if totalKeys % 100 == 0 {
                        print("Keys pressed: \(totalKeys)")
                    }
                }
            }

            // Handle modifier key releases
            // Check which modifiers were released
            if !currentFlags.contains(.maskControl) && lastFlags.contains(.maskControl) {
                pressedKeys.remove(59) // Left Control
                pressedKeys.remove(62) // Right Control
            }
            if !currentFlags.contains(.maskShift) && lastFlags.contains(.maskShift) {
                pressedKeys.remove(56) // Left Shift
                pressedKeys.remove(60) // Right Shift
            }
            if !currentFlags.contains(.maskAlternate) && lastFlags.contains(.maskAlternate) {
                pressedKeys.remove(58) // Left Option
                pressedKeys.remove(61) // Right Option
            }
            if !currentFlags.contains(.maskCommand) && lastFlags.contains(.maskCommand) {
                pressedKeys.remove(55) // Left Cmd
                pressedKeys.remove(54) // Right Cmd
            }
            if !currentFlags.contains(.maskSecondaryFn) && lastFlags.contains(.maskSecondaryFn) {
                pressedKeys.remove(63) // Fn
            }
            // Note: Caps Lock doesn't need release tracking as it's a toggle

            lastFlags = currentFlags
        }
    }

    private func setupSignalHandlers() {
        // Use traditional signal handling instead of DispatchSource
        signal(SIGINT) { _ in
            // Minimal signal handler - just exit
            // Swift cleanup and app termination will be handled by applicationWillTerminate
            exit(0)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !isShuttingDown else { return }
        isShuttingDown = true

        print("\n🛑 Application terminating...")
        atomicSaveCounters()
        saveStatistics()

        // Cleanup timers
        updateTimer?.invalidate()
        saveTimer?.invalidate()
        tapMonitorTimer?.invalidate()

        // Disable event tap
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
    }

    // NSWindowDelegate method - handle Cmd+W to hide instead of close
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Hide the window instead of closing it
        window?.orderOut(nil)
        atomicSaveCounters()
        return false
    }

    // Add method to show the window when clicking dock icon
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            window?.makeKeyAndOrderFront(nil)
            updateWindowTitle()
        }
        return true
    }

    // MARK: - Persistent Storage

    private func ensureDataDirectoryExists() {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: dataDirectory.path) {
            do {
                try fileManager.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
                print("✓ Created data directory at \(dataDirectory.path)")
            } catch {
                print("⚠️  Failed to create data directory: \(error)")
            }
        }
    }

    private func atomicSaveCounters() {
        ensureDataDirectoryExists()

        // Check for day boundary before saving
        checkAndHandleDayBoundary()

        // Update today's data in dailyStats
        if totalKeys > 0 || !keyCounts.isEmpty {
            dailyStats[currentDay] = DailyData(totalKeys: totalKeys, keyCounts: keyCounts)
        }

        // Prepare data for JSON serialization
        let data: [String: Any] = [
            "currentDay": currentDay,
            "dailyStats": dailyStats.mapValues { dailyData -> [String: Any] in
                return [
                    "totalKeys": dailyData.totalKeys,
                    "keyCounts": dailyData.keyCounts
                ]
            }
        ]

        do {
            let jsonData = try JSONSerialization.data(withJSONObject: data, options: .prettyPrinted)

            // Write to temporary file first
            try jsonData.write(to: URL(fileURLWithPath: dataFileTmp), options: .atomic)

            // Atomic rename
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: dataFile) {
                try fileManager.removeItem(atPath: dataFile)
            }
            try fileManager.moveItem(atPath: dataFileTmp, toPath: dataFile)

            print("✓ Saved daily stats for \(dailyStats.count) days to \(dataFile)")
        } catch {
            print("⚠️  Failed to save counters: \(error)")
        }
    }

    private func loadCounters() {
        let fileManager = FileManager.default

        guard fileManager.fileExists(atPath: dataFile) else {
            print("No existing data file found, starting fresh")
            cleanupOldData() // Still clean up in case of manual edits
            return
        }

        do {
            let jsonData = try Data(contentsOf: URL(fileURLWithPath: dataFile))
            guard let data = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                print("⚠️  Invalid data format in \(dataFile)")
                return
            }

            // Load daily stats format
            guard let loadedCurrentDay = data["currentDay"] as? String,
                  let dailyStatsDict = data["dailyStats"] as? [String: [String: Any]] else {
                print("⚠️  Invalid data format in \(dataFile)")
                return
            }

            currentDay = loadedCurrentDay

            // Load all daily statistics
            for (dateString, dayData) in dailyStatsDict {
                if let total = dayData["totalKeys"] as? Int,
                   let counts = dayData["keyCounts"] as? [String: Int] {
                    var dailyData = DailyData()
                    dailyData.totalKeys = total
                    dailyData.keyCounts = counts
                    dailyStats[dateString] = dailyData
                }
            }

            // Load today's data if it exists
            if let todayData = dailyStats[currentDay] {
                keyCounts = todayData.getKeyCounts()
                totalKeys = todayData.totalKeys
            } else {
                // Start fresh for today
                keyCounts = [:]
                totalKeys = 0
            }

            print("✓ Loaded daily statistics for \(dailyStats.count) days")
            print("  Today (\(currentDay)): \(totalKeys) keys")

            // Clean up old data after loading
            cleanupOldData()

        } catch {
            print("⚠️  Failed to load counters: \(error)")
        }
    }

    // MARK: - Statistics Export

    private func saveStatistics() {
        ensureDataDirectoryExists()

        // Generate timestamped filename
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = formatter.string(from: Date())
        let statsFile = dataDirectory.appendingPathComponent("keycounter_stats_\(timestamp).txt").path

        var report = ""
        report += "========================================\n"
        report += "  KeyCounter Statistics Report\n"
        report += "========================================\n"
        report += "Generated: \(Date())\n\n"

        // Calculate overall totals
        var overallTotal = 0
        var overallKeyCounts: [UInt16: Int] = [:]

        // Sort dates for chronological display
        let sortedDates = dailyStats.keys.sorted()

        report += "DAILY BREAKDOWN (Last 30 Days)\n"
        report += "========================================\n\n"

        if sortedDates.isEmpty {
            report += "No statistics recorded yet.\n\n"
        } else {
            for dateString in sortedDates {
                guard let dayData = dailyStats[dateString] else { continue }

                overallTotal += dayData.totalKeys

                // Merge key counts
                for (keyString, count) in dayData.keyCounts {
                    if let keyCode = UInt16(keyString) {
                        overallKeyCounts[keyCode, default: 0] += count
                    }
                }

                report += "Date: \(dateString)\n"
                report += "Total Keys: \(dayData.totalKeys)\n"

                // Top 10 keys for this day
                let dayCounts = dayData.getKeyCounts()
                let sortedKeys = dayCounts.sorted { $0.value > $1.value }.prefix(10)

                if !sortedKeys.isEmpty {
                    report += "Top 10 Keys:\n"
                    for (rank, (keyCode, count)) in sortedKeys.enumerated() {
                        let keyName = keyCodeMap[keyCode] ?? "Key \(keyCode)"
                        report += "  \(rank + 1). \(keyName): \(count)\n"
                    }
                }

                report += "\n"
            }
        }

        report += "========================================\n"
        report += "OVERALL STATISTICS (All Days)\n"
        report += "========================================\n\n"
        report += "Total Days: \(sortedDates.count)\n"
        report += "Total Keys Pressed: \(overallTotal)\n"
        report += "Average Keys Per Day: \(sortedDates.isEmpty ? 0 : overallTotal / sortedDates.count)\n\n"

        // Overall top 20 keys
        let overallSortedKeys = overallKeyCounts.sorted { $0.value > $1.value }.prefix(20)

        if !overallSortedKeys.isEmpty {
            report += "Top 20 Most Pressed Keys (All Time):\n"
            for (rank, (keyCode, count)) in overallSortedKeys.enumerated() {
                let keyName = keyCodeMap[keyCode] ?? "Key \(keyCode)"
                let percentage = overallTotal > 0 ? Double(count) / Double(overallTotal) * 100.0 : 0.0
                report += String(format: "%2d. %-20s: %7d (%5.2f%%)\n", rank + 1, keyName, count, percentage)
            }
        }

        report += "\n========================================\n"

        // Write to file
        do {
            try report.write(toFile: statsFile, atomically: true, encoding: .utf8)
            print("📊 Statistics saved to \(statsFile)")
        } catch {
            print("⚠️  Failed to save statistics: \(error)")
        }
    }

}

// Main entry point
let app = NSApplication.shared
let delegate = KeyCounter()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
app.run()
