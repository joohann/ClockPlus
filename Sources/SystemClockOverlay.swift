import AppKit

/// A nearly invisible window over the time of the macOS menu bar clock, on every screen.
/// A click on the time opens Clock Plus instead of Notification Center; a click on the
/// date is not covered and still reaches macOS.
///
/// The window is just above the status items, joins every Space and stays out of full-screen
/// apps (no .fullScreenAuxiliary), where the menu bar is hidden anyway.
@MainActor
final class SystemClockOverlay {
    /// Called with the clicked area; the app shows its menu from there.
    var onClick: (ClickAreaView) -> Void = { _ in }
    var locator = SystemClockLocator()
    /// Tints the area, to check where it sits (config.json: showClickArea).
    var showsArea = false { didSet { panels.values.forEach { ($0.contentView as? ClickAreaView)?.showsArea = showsArea } } }
    var isEnabled = false { didSet { if isEnabled != oldValue { update() } } }
    private var panels: [CGDirectDisplayID: NSPanel] = [:]

    init() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    /// Places or removes the windows; cheap enough to call on every clock tick.
    func update() {
        var wanted: [CGDirectDisplayID: NSRect] = [:]
        if isEnabled {
            for screen in NSScreen.screens {
                guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
                      let area = locator.timeArea(on: screen) else { continue }
                wanted[id] = area
            }
        }
        for (id, panel) in panels where wanted[id] == nil {
            panel.orderOut(nil)
            panels[id] = nil
        }
        for (id, area) in wanted {
            let panel = panels[id] ?? makePanel()
            panels[id] = panel
            if panel.frame != area { panel.setFrame(area, display: true) }
            if !panel.isVisible { panel.orderFrontRegardless() }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let view = ClickAreaView(rightInset: locator.rightInset)
        view.showsArea = showsArea
        view.onMouseDown = { [weak self] view in self?.onClick(view) }
        panel.contentView = view
        return panel
    }
}

/// The content of the overlay: catches the click and draws the highlight while the menu is open.
final class ClickAreaView: NSView {
    var onMouseDown: (ClickAreaView) -> Void = { _ in }
    var isHighlighted = false { didSet { needsDisplay = true } }
    var showsArea = false { didSet { needsDisplay = true } }
    private let rightInset: CGFloat

    init(rightInset: CGFloat) {
        self.rightInset = rightInset
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("ClickAreaView is not used from a nib") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        // Hidden Bar repeats clicks on the clock; only the user's own click opens anything.
        guard Self.isFromUser(event) else {
            Log.app.debug("Ignored a click sent by another app (pid \(Self.sourcePID(event), privacy: .public))")
            return
        }
        onMouseDown(self)
    }

    /// A click from the hardware (source pid 0) or from Clock Plus itself, not one another app posted.
    static func isFromUser(_ event: NSEvent) -> Bool {
        let pid = sourcePID(event)
        return pid == 0 || pid == Int64(getpid())
    }

    static func sourcePID(_ event: NSEvent) -> Int64 {
        event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) ?? 0
    }

    override func draw(_ dirtyRect: NSRect) {
        // Fully transparent pixels let clicks through, so the area keeps a trace of colour.
        (showsArea ? NSColor.systemRed.withAlphaComponent(0.35) : NSColor.white.withAlphaComponent(0.01)).setFill()
        bounds.fill()
        // While checking the area (showClickArea) the pill is drawn too, to line it up.
        if isHighlighted || showsArea {
            NSColor.white.withAlphaComponent(0.22).setFill()
            let pill = pillRect
            NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        }
    }

    /// A capsule around the time, like macOS draws behind a clicked menu bar item: equal room
    /// on both sides of the time, and as high as the menu bar text sits (a little above centre).
    private var pillRect: NSRect {
        let height = min(bounds.height - 8, 24)
        let padding: CGFloat = 6
        let timeStart = bounds.minX + 9   // measured: the time starts about 9 points into the area
        let timeEnd = bounds.maxX - rightInset
        return NSRect(x: timeStart - padding, y: bounds.midY - height / 2 + 2,
                      width: timeEnd - timeStart + 2 * padding, height: height)
    }
}
