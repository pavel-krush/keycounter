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

    private var refreshTimer: Timer?
    private var saveTimer: Timer?
    private var monitorTimer: Timer?

    // MARK: - NSApplicationDelegate

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        startTracker()
        startTimers()
        tracker.ensureRunning()
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        saveTimer?.invalidate()
        monitorTimer?.invalidate()
        tracker.stop()
        store.save()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            window.makeKeyAndOrderFront(nil)
            refreshView()
        }
        return true
    }

    // Hide instead of close so the tracker keeps running.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        window.orderOut(nil)
        store.save()
        return false
    }

    // MARK: - Setup

    private func buildMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(NSMenuItem(title: "Quit KeyCounter",
                                   action: #selector(NSApplication.terminate(_:)),
                                   keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(NSMenuItem(title: "Close Window",
                                    action: #selector(NSWindow.performClose(_:)),
                                    keyEquivalent: "w"))
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        NSApplication.shared.mainMenu = main
    }

    private func buildWindow() {
        let buttonStripHeight: CGFloat = 30
        let canvas = KeyboardLayout.canvasSize
        let windowSize = NSSize(width: canvas.width,
                                height: canvas.height + buttonStripHeight)

        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: windowSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.backgroundColor = .darkGray
        window.delegate = self
        window.isReleasedWhenClosed = false

        let container = NSView(frame: NSRect(origin: .zero, size: windowSize))

        keyboardView = KeyboardView(frame: NSRect(origin: .zero, size: canvas))
        container.addSubview(keyboardView)

        graphView = GraphView(frame: NSRect(origin: .zero, size: canvas))
        graphView.isHidden = true
        container.addSubview(graphView)

        toggleButton = NSButton(frame: NSRect(
            x: canvas.width - 130,
            y: canvas.height + 3,
            width: 120, height: 25
        ))
        toggleButton.title = "Show All Time"
        toggleButton.bezelStyle = .rounded
        toggleButton.target = self
        toggleButton.action = #selector(toggleMode(_:))
        container.addSubview(toggleButton)

        graphButton = NSButton(frame: NSRect(
            x: canvas.width - 230,
            y: canvas.height + 3,
            width: 95, height: 25
        ))
        graphButton.title = "Show Graph"
        graphButton.bezelStyle = .rounded
        graphButton.target = self
        graphButton.action = #selector(toggleGraph(_:))
        container.addSubview(graphButton)

        window.contentView = container
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        refreshView()
    }

    private func startTracker() {
        tracker.onKey = { [weak self] code in
            self?.store.recordKey(code)
        }
        tracker.onTrustChange = { [weak self] _ in
            // Repaint to update the title text now that permission state changed.
            self?.refreshView()
        }
    }

    private func startTimers() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.refreshView()
        }
        saveTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            self?.store.save()
        }
        monitorTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.tracker.ensureRunning()
        }
    }

    // MARK: - View

    @objc private func toggleMode(_ sender: NSButton) {
        showAllTime.toggle()
        sender.title = showAllTime ? "Show Today" : "Show All Time"
        refreshView()
    }

    @objc private func toggleGraph(_ sender: NSButton) {
        showGraph.toggle()
        sender.title = showGraph ? "Show Heatmap" : "Show Graph"
        keyboardView.isHidden = showGraph
        graphView.isHidden = !showGraph
        refreshView()
    }

    private func refreshView() {
        let stats = showAllTime ? store.allTime : store.today

        if showGraph {
            updateGraph()
        } else {
            keyboardView.update(counts: stats.keyCounts)
        }

        if !tracker.isTrusted {
            window.title = "KeyCounter — waiting for Accessibility permission…"
            return
        }
        if showAllTime {
            window.title = "KeyCounter — All Time — \(stats.totalKeys) keys"
        } else {
            window.title = "KeyCounter — \(store.todayKey) — \(stats.totalKeys) keys today"
        }
    }

    private func updateGraph() {
        if showAllTime {
            let totals = store.dailyTotals()
            // Show MM-DD only (year is implied by the 30-day retention window).
            let bars = totals.map { GraphView.Bar(label: String($0.day.suffix(5)), value: $0.total) }
            graphView.update(bars: bars, title: "Keys per day — last 30 days")
        } else {
            let hours = store.today.hourCounts
            let bars = (0..<24).map { h in
                GraphView.Bar(label: String(format: "%02d", h), value: hours[h] ?? 0)
            }
            graphView.update(bars: bars, title: "Keys per hour — today")
        }
    }
}
