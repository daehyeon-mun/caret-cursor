import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var status: NSStatusItem!
    private var panel: NSPanel!
    private var companion: Companion!
    private var timer: Timer?
    private var counters = AppDelegate.readCounters()
    private var lastDraw = 0.0

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            guard let shader = Bundle.main.url(forResource: "Caret", withExtension: "metal") else {
                throw CocoaError(.fileNoSuchFile)
            }
            companion = try Companion(renderer: ToyRenderer(shader: shader), preferences: Preferences())
        } catch { fail(error); return }

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let button = status.button!
        let icon = NSApp.applicationIconImage.copy() as? NSImage
        icon?.size = NSSize(width: 22, height: 22)
        button.image = icon
        button.setAccessibilityLabel("Caret Cursor")
        button.toolTip = "Caret Cursor"
        button.target = self
        button.action = #selector(toggle)
        panel = NSPanel(contentRect: .zero, styleMask: [.titled,.closable,.fullSizeContentView],
                        backing: .buffered, defer: false)
        panel.contentViewController = companion.controls
        panel.setContentSize(companion.controls.view.fittingSize)
        panel.isReleasedWhenClosed = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        let timer = Timer(timeInterval: 1/60, repeats: true) { [weak self] _ in self?.tick() }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
        if !UserDefaults.standard.bool(forKey: "introduced") {
            DispatchQueue.main.async { self.showPanel() }
            UserDefaults.standard.set(true, forKey: "introduced")
        }
    }

    @objc private func toggle() {
        if panel.isVisible { panel.orderOut(nil) } else { showPanel() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return true
    }

    func applicationDidResignActive(_ notification: Notification) {
        panel?.orderOut(nil)
    }

    private func showPanel() {
        guard let panel, let status else { return }
        if let anchor = status.button?.window, let screen = anchor.screen,
           screen.frame.intersects(anchor.frame) {
            let area = screen.visibleFrame
            let x = min(max(area.minX,anchor.frame.midX-panel.frame.width/2),area.maxX-panel.frame.width)
            panel.setFrameTopLeftPoint(NSPoint(x:x,y:area.maxY-6))
        } else { panel.center() }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func fail(_ error: Error) {
        timer?.invalidate()
        let alert = NSAlert(error: error)
        alert.messageText = "Caret Cursor could not draw the character."
        alert.informativeText = "A Mac with Metal support is required. \(error)"
        alert.runModal()
        NSApp.terminate(nil)
    }

    // Read only event totals. A tap shorter than one frame still increments the counter.
    static func readCounters() -> [UInt32] {
        [CGEventType.leftMouseDown,.rightMouseDown,.otherMouseDown,.scrollWheel].map {
            CGEventSource.counterForEventType(.combinedSessionState, eventType: $0)
        }
    }

    private func tick() {
        let now = CACurrentMediaTime()

        let pointer = NSEvent.mouseLocation
        let open = panel.isVisible
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        let next = Self.readCounters()
        var changes = 0
        for i in counters.indices where counters[i] != next[i] { changes |= 1 << i }
        counters = next
        if !open && !companion.preferences.enabled { lastDraw = now; return }
        let m = companion.motion
        if changes == 0 && [.idle,.sit,.sleep].contains(open ? companion.previewMove : m.move) &&
            NSEvent.pressedMouseButtons == 0 && pointer == previousPoint && now-lastDraw < 1/20 { return }
        previousPoint = pointer
        let elapsed = min(0.1,now-lastDraw)
        lastDraw = now
        do {
            try companion.update(dt: elapsed, pointer: pointer, screen: screen.frame,
                                 buttons: NSEvent.pressedMouseButtons, clicks: changes & 7,
                                 scroll: changes & 8 != 0 ? 1 : 0, panelOpen: open)
        } catch { fail(error) }
    }
    private var previousPoint = CGPoint.zero
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()
