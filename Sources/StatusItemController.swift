import AppKit

/// Owns the status item. Shows the clock text with fixed-width digits, so it never shifts,
/// or, when the macOS clock opens Clock Plus, a small clock-with-plus icon as a fallback.
/// A click is passed on (`onClick`); the app decides between the menu and the settings window.
@MainActor
final class StatusItemController: NSObject {
    var onClick: () -> Void = {}
    private let item: NSStatusItem
    private var shownText = ""
    private var showsIcon = false

    init(accessibilityTitle: String) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        item.autosaveName = "clock"   // keeps the position the user drags it to (Cmd-drag)
        guard let button = item.button else { return }
        button.font = .monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
        button.setAccessibilityTitle(accessibilityTitle)
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseDown, .rightMouseDown])
    }

    /// Shows a menu from the status item, as if it were attached to it.
    func popUp(_ menu: NSMenu) {
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func clicked() { onClick() }

    /// Where the clock sits and whether it can be seen: a full menu bar (or the notch) hides
    /// the newest items without telling the app. Logged at launch for diagnostics.
    func logPlacement() {
        guard let window = item.button?.window else {
            Log.app.notice("Status item has no window")
            return
        }
        let visible = window.occlusionState.contains(.visible)
        let frame = window.frame
        Log.app.notice("Status item at x \(Int(frame.minX), privacy: .public), width \(Int(frame.width), privacy: .public), visible \(visible, privacy: .public), screen width \(Int(window.screen?.frame.width ?? 0), privacy: .public)")
    }

    func show(_ text: String) {
        guard let button = item.button else { return }
        if showsIcon {
            showsIcon = false
            button.image = nil
        }
        guard text != shownText else { return }
        shownText = text
        button.title = text
    }

    func showIcon() {
        guard !showsIcon, let button = item.button else { return }
        showsIcon = true
        shownText = ""
        button.title = ""
        button.image = Self.icon
    }

    /// The app icon's clock and plus as a one-colour template image, so it follows the menu bar.
    private static let icon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let clock = NSBezierPath(ovalIn: NSRect(x: 1.5, y: 2.5, width: 13, height: 13))
            clock.lineWidth = 1.5
            NSColor.black.setStroke()
            clock.stroke()
            let hands = NSBezierPath()
            hands.lineWidth = 1.5
            hands.lineCapStyle = .round
            hands.move(to: NSPoint(x: 8, y: 9))
            hands.line(to: NSPoint(x: 5.2, y: 10.6))
            hands.move(to: NSPoint(x: 8, y: 9))
            hands.line(to: NSPoint(x: 11.2, y: 11.8))
            hands.stroke()
            // The plus, cut free from the clock by a transparent ring.
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(ovalIn: NSRect(x: 9, y: 0, width: 9.5, height: 9.5)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            let plus = NSBezierPath()
            plus.lineWidth = 1.6
            plus.lineCapStyle = .round
            plus.move(to: NSPoint(x: 11.2, y: 4.75))
            plus.line(to: NSPoint(x: 16.2, y: 4.75))
            plus.move(to: NSPoint(x: 13.7, y: 2.25))
            plus.line(to: NSPoint(x: 13.7, y: 7.25))
            plus.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
