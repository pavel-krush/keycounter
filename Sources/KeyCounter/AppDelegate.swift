import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let store = Store()
    private let tracker = EventTracker()

    private var window: NSWindow!
    private var keyboardView: KeyboardView!
    private var graphView: GraphView!
    private var toggleButton: NSButton!
    private var graphButton: NSButton!
    private var showAllTime = false
    private var showGraph = false

    private var timers: [Timer] = []

    // Redraw bookkeeping: repaint only when the data or the view mode moved.
    private var renderedRevision = -1
    private var needsRedraw = true

    private static let windowAutosaveName = "KeyCounterMainWindow"
    private static let buttonStripHeight: CGFloat = 30

    // MARK: - NSApplicationDelegate

    func applicationDidFinishLaunching(_ notification: Notification) {
        wireTracker()
        tracker.ensureRunning()
        buildMenu()
        buildWindow()
        startTimers()
    }

    func applicationWillTerminate(_ notification: Notification) {
        timers.forEach { $0.invalidate() }
        timers.removeAll()
        tracker.stop()
        store.save()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            window.makeKeyAndOrderFront(nil)
            invalidateView()
        }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    // MARK: - NSWindowDelegate

    // Hide instead of close so the tracker keeps running.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        window.orderOut(nil)
        store.save()
        return false
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        invalidateView()
    }

    // MARK: - Setup

    private func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Hide KeyCounter",
                                   action: #selector(NSApplication.hide(_:)),
                                   keyEquivalent: "h"))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Quit KeyCounter",
                                   action: #selector(NSApplication.terminate(_:)),
                                   keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(NSMenuItem(title: "Minimize",
                                      action: #selector(NSWindow.performMiniaturize(_:)),
                                      keyEquivalent: "m"))
        windowMenu.addItem(NSMenuItem(title: "Close Window",
                                      action: #selector(NSWindow.performClose(_:)),
                                      keyEquivalent: "w"))
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        NSApplication.shared.mainMenu = main
    }

    private func buildWindow() {
        let strip = Self.buttonStripHeight
        let canvas = KeyboardLayout.canvasSize

        // Open at 1:1 with the layout, but never wider than the screen — the
        // views scale down happily, an off-screen window doesn't.
        var windowSize = NSSize(width: canvas.width, height: canvas.height + strip)
        if let visible = NSScreen.main?.visibleFrame, windowSize.width > visible.width {
            let scale = visible.width / windowSize.width
            windowSize = NSSize(width: visible.width, height: canvas.height * scale + strip)
        }

        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: windowSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.backgroundColor = .darkGray
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: min(canvas.width / 2, windowSize.width),
                                       height: canvas.height / 2 + strip)

        let plotHeight = windowSize.height - strip
        let container = NSView(frame: NSRect(origin: .zero, size: windowSize))
        let plotFrame = NSRect(x: 0, y: 0, width: windowSize.width, height: plotHeight)

        keyboardView = KeyboardView(frame: plotFrame)
        keyboardView.autoresizingMask = [.width, .height]
        container.addSubview(keyboardView)

        graphView = GraphView(frame: plotFrame)
        graphView.autoresizingMask = [.width, .height]
        graphView.isHidden = true
        container.addSubview(graphView)

        graphButton = makeButton(title: "Show Graph",
                                 action: #selector(toggleGraph(_:)),
                                 frame: NSRect(x: windowSize.width - 230, y: plotHeight + 3,
                                               width: 95, height: 25))
        container.addSubview(graphButton)

        toggleButton = makeButton(title: "Show All Time",
                                  action: #selector(toggleMode(_:)),
                                  frame: NSRect(x: windowSize.width - 130, y: plotHeight + 3,
                                                width: 120, height: 25))
        container.addSubview(toggleButton)

        window.contentView = container
        window.setFrameAutosaveName(Self.windowAutosaveName)
        if !window.setFrameUsingName(Self.windowAutosaveName) {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        refreshView()
    }

    private func makeButton(title: String, action: Selector, frame: NSRect) -> NSButton {
        let button = NSButton(frame: frame)
        button.title = title
        button.bezelStyle = .rounded
        button.target = self
        button.action = action
        // Stay glued to the top-right corner as the window grows.
        button.autoresizingMask = [.minXMargin, .minYMargin]
        return button
    }

    private func wireTracker() {
        tracker.onKey = { [weak self] code in
            self?.store.recordKey(code)
        }
        tracker.onTrustChange = { [weak self] _ in
            // Repaint to update the title text now that permission state changed.
            self?.invalidateView()
        }
    }

    private func startTimers() {
        timers = [
            Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                self?.tick()
            },
            Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
                self?.store.save()
            },
            Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                self?.tracker.ensureRunning()
            },
        ]
    }

    // MARK: - View

    @objc private func toggleMode(_ sender: NSButton) {
        showAllTime.toggle()
        sender.title = showAllTime ? "Show Today" : "Show All Time"
        invalidateView()
    }

    @objc private func toggleGraph(_ sender: NSButton) {
        showGraph.toggle()
        sender.title = showGraph ? "Show Heatmap" : "Show Graph"
        keyboardView.isHidden = showGraph
        graphView.isHidden = !showGraph
        invalidateView()
    }

    private func invalidateView() {
        needsRedraw = true
        tick()
    }

    /// Cheap no-op unless something actually changed and the window is on screen.
    private func tick() {
        guard window != nil, window.isVisible,
              window.occlusionState.contains(.visible) else {
            // Repaint once we are back on screen, whatever happened meanwhile.
            needsRedraw = true
            return
        }
        guard needsRedraw || store.revision != renderedRevision else { return }
        needsRedraw = false
        renderedRevision = store.revision
        refreshView()
    }

    private func refreshView() {
        let stats = showAllTime ? store.allTime : store.today

        if showGraph {
            updateGraph()
        } else {
            keyboardView.update(counts: stats.keyCounts)
        }

        window.title = windowTitle(for: stats)
    }

    private func windowTitle(for stats: DailyStats) -> String {
        guard tracker.isTrusted else {
            return "KeyCounter — waiting for Accessibility permission…"
        }
        return showAllTime
            ? "KeyCounter — All Time — \(stats.totalKeys) keys"
            : "KeyCounter — \(store.todayKey) — \(stats.totalKeys) keys today"
    }

    private func updateGraph() {
        if showAllTime {
            // Show MM-DD only (year is implied by the 30-day retention window).
            let bars = store.dailyTotals().map {
                GraphView.Bar(label: String($0.day.suffix(5)), value: $0.total)
            }
            graphView.update(bars: bars, title: "Keys per day — last \(Store.retentionDays) days")
        } else {
            let hours = store.today.hourCounts
            let bars = (0..<24).map { hour in
                GraphView.Bar(label: String(format: "%02d", hour), value: hours[hour] ?? 0)
            }
            graphView.update(bars: bars, title: "Keys per hour — today")
        }
    }
}
