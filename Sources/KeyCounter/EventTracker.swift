import Cocoa

enum EventTrackerError: Error {
    case tapCreateFailed
}

final class EventTracker {
    var onKey: ((UInt16) -> Void)?
    var onTrustChange: ((Bool) -> Void)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var pressedKeys: Set<UInt16> = []
    private var hasPrompted = false
    private var lastTrusted = false

    // Caps Lock is a toggle: macOS emits flagsChanged on each press but never
    // pairs it with a release, so we always count it as a press.
    private static let capsLockCode: UInt16 = 57

    /// Cached — refreshed by `ensureRunning()`, which the app polls. Cheap to
    /// read from the redraw path.
    var isTrusted: Bool { lastTrusted }

    // Tries to bring the event tap up. Safe to call repeatedly; does nothing
    // if already running. If accessibility is not granted yet, prompts the
    // user once and otherwise just waits — the app stays alive so the system
    // permission dialog isn't dismissed along with it.
    func ensureRunning() {
        let trusted = AXIsProcessTrusted()
        if trusted != lastTrusted {
            lastTrusted = trusted
            onTrustChange?(trusted)
        }

        guard trusted else {
            if !hasPrompted {
                hasPrompted = true
                let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                _ = AXIsProcessTrustedWithOptions(opts)
            }
            return
        }

        if let tap, CGEvent.tapIsEnabled(tap: tap) { return }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
            if CGEvent.tapIsEnabled(tap: tap) { return }
        }
        stop()
        do {
            try createTap()
        } catch {
            NSLog("KeyCounter: event tap creation failed, will retry")
        }
    }

    func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        pressedKeys.removeAll()
    }

    private func createTap() throws {
        let mask = (1 << CGEventType.keyDown.rawValue)
                 | (1 << CGEventType.keyUp.rawValue)
                 | (1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let tracker = Unmanaged<EventTracker>.fromOpaque(refcon).takeUnretainedValue()
            tracker.handle(event: event, type: type)
            return Unmanaged.passUnretained(event)
        }

        guard let newTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            throw EventTrackerError.tapCreateFailed
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: newTap, enable: true)

        tap = newTap
        runLoopSource = source
        // Whatever was held down before the tap existed is unknowable now.
        pressedKeys.removeAll()
    }

    private func handle(event: CGEvent, type: CGEventType) {
        // These two arrive regardless of the event mask; re-arming here beats
        // waiting for the next monitor tick.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            pressedKeys.removeAll()
            return
        }

        let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        switch type {
        case .keyDown:
            // Auto-repeat re-sends keyDown without an intervening keyUp.
            if pressedKeys.insert(code).inserted {
                onKey?(code)
            }
        case .keyUp:
            pressedKeys.remove(code)
        case .flagsChanged:
            // No press/release distinction in the event, so track it ourselves.
            if code == Self.capsLockCode {
                onKey?(code)
            } else if pressedKeys.remove(code) == nil {
                pressedKeys.insert(code)
                onKey?(code)
            }
        default:
            break
        }
    }
}
