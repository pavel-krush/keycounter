import Cocoa
import Foundation

class KeyCounter {
    private var keyCounts: [UInt16: Int] = [:]
    private var totalKeys: Int = 0
    private let startTime = Date()
    private var eventTap: CFMachPort?
    private var signalSource: DispatchSourceSignal?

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

    init() {
        setupEventTap()
        setupSignalHandlers()
        displayInitialMessage()
    }

    private func displayInitialMessage() {
        print("========================================")
        print("    macOS Keyboard Event Counter")
        print("========================================")
        print("Started monitoring at: \(startTime)")
        print("Press Ctrl+C to stop and show statistics")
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

        // Create event tap
        let eventMask = (1 << CGEventType.keyDown.rawValue)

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

    private func handleKeyEvent(event: CGEvent, type: CGEventType) {
        guard type == .keyDown else { return }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        keyCounts[keyCode, default: 0] += 1
        totalKeys += 1

        // Print live feedback every 100 keys
        if totalKeys % 100 == 0 {
            print("Keys pressed: \(totalKeys)")
        }
    }

    private func setupSignalHandlers() {
        // Block the SIGINT signal so it can be handled by DispatchSource
        signal(SIGINT, SIG_IGN)

        let sigintSource = DispatchSource.makeSignalSource(signal: SIGINT, queue: .global())
        sigintSource.setEventHandler { [weak self] in
            print("\n\n🛑 Stopping...")
            self?.cleanup()
            self?.displayStatistics()
            CFRunLoopStop(CFRunLoopGetMain())
            exit(0)
        }
        sigintSource.resume()

        // Keep a reference to prevent deallocation
        self.signalSource = sigintSource
    }

    private func cleanup() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
    }

    func displayStatistics() {
        let duration = Date().timeIntervalSince(startTime)

        print("\n========================================")
        print("       KEYBOARD STATISTICS")
        print("========================================")
        print("Duration: \(formatDuration(duration))")
        print("Total keys pressed: \(totalKeys)")
        print("Average: \(String(format: "%.2f", Double(totalKeys) / duration)) keys/second")
        print("Unique keys: \(keyCounts.count)")
        print("========================================\n")

        // Sort by frequency
        let sortedKeys = keyCounts.sorted { $0.value > $1.value }

        print("KEY FREQUENCY (Top 30):")
        print("----------------------------------------")
        print(String(format: "%-20@ %8@ %8@", "Key" as NSString, "Count" as NSString, "Percent" as NSString))
        print("----------------------------------------")

        for (keyCode, count) in sortedKeys.prefix(30) {
            let keyName = keyCodeMap[keyCode] ?? "Unknown (\(keyCode))"
            let percentage = (Double(count) / Double(totalKeys)) * 100
            print(String(format: "%-20@ %8d %7.2f%%", keyName as NSString, count, percentage))
        }

        print("----------------------------------------")

        // Save to file
        saveStatistics(sortedKeys: sortedKeys, duration: duration)
    }

    private func saveStatistics(sortedKeys: [(key: UInt16, value: Int)], duration: TimeInterval) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = dateFormatter.string(from: startTime)
        let filename = "keycounter_stats_\(timestamp).txt"

        var output = """
        ========================================
               KEYBOARD STATISTICS
        ========================================
        Started: \(startTime)
        Duration: \(formatDuration(duration))
        Total keys pressed: \(totalKeys)
        Average: \(String(format: "%.2f", Double(totalKeys) / duration)) keys/second
        Unique keys: \(keyCounts.count)
        ========================================

        COMPLETE KEY FREQUENCY:
        ----------------------------------------

        """

        output += String(format: "%-20@ %8@ %8@\n", "Key" as NSString, "Count" as NSString, "Percent" as NSString)
        output += "----------------------------------------\n"

        for (keyCode, count) in sortedKeys {
            let keyName = keyCodeMap[keyCode] ?? "Unknown (\(keyCode))"
            let percentage = (Double(count) / Double(totalKeys)) * 100
            let line = String(format: "%-20@ %8d %7.2f%%\n", keyName as NSString, count, percentage)
            output += line
        }

        do {
            try output.write(toFile: filename, atomically: true, encoding: .utf8)
            print("\n✓ Statistics saved to: \(filename)")
        } catch {
            print("\n⚠️  Failed to save statistics: \(error)")
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        let seconds = Int(duration) % 60

        if hours > 0 {
            return String(format: "%dh %dm %ds", hours, minutes, seconds)
        } else if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%ds", seconds)
        }
    }

    func run() {
        CFRunLoopRun()
    }
}

// Main entry point
let counter = KeyCounter()
counter.run()
