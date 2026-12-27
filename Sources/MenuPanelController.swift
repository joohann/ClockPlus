import AppKit

/// Shows a menu's items in a small panel that looks like a menu but is not one. Used while
/// Hidden Bar runs: Hidden Bar's expand, repeated click and activation close a real menu, while
/// this panel stays until the user's own click elsewhere, Esc, or a choice.
///
/// The content comes from the same NSMenu as the real menu (MenuBuilder), so titles, tooltips
/// and actions are defined once.
@MainActor
final class MenuPanelController: NSObject {
    var onClose: () -> Void = {}
    private var panel: MenuPanel?
    private var makeMenu: () -> NSMenu = { NSMenu() }
    private var anchor = NSRect.zero
    private var monitors: [Any] = []
    private let tooltip = MenuTooltip()

    var isOpen: Bool { panel != nil }

    /// Opens under `anchor` (screen coordinates), left edges aligned, kept on screen.
    func show(below anchor: NSRect, menu makeMenu: @escaping () -> NSMenu) {
        close()
        self.anchor = anchor
        self.makeMenu = makeMenu
        let panel = MenuPanel()
        panel.onEscape = { [weak self] in self?.close() }
        self.panel = panel
        layout()
        panel.orderFrontRegardless()
        panel.makeKey()
        watchClicksOutside()
    }

    /// Rebuilds the rows, so times stay current while the panel is open.
    func refresh() {
        guard panel != nil else { return }
        layout()
    }

    func close() {
        guard let panel else { return }
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        tooltip.hide()
        panel.orderOut(nil)
        self.panel = nil
        onClose()
    }

    // MARK: Layout

    private func layout() {
        guard let panel else { return }
        let menu = makeMenu()
        menu.delegate?.menuNeedsUpdate?(menu)
        let rows = menu.items.map { item -> NSView in
            item.isSeparatorItem ? MenuSeparatorView() : MenuRowView(item: item, tooltip: tooltip) { [weak self] picked in
                self?.close()
                (picked as? ActionMenuItem)?.perform()
            }
        }
        let width = (rows.compactMap { ($0 as? MenuRowView)?.preferredWidth }.max() ?? 160) + 2 * MenuPanel.inset
        let height = rows.reduce(2 * MenuPanel.inset) { $0 + $1.frame.height }

        let content = MenuPanelContent(frame: NSRect(x: 0, y: 0, width: width, height: height))
        var y = MenuPanel.inset
        for row in rows {
            row.frame = NSRect(x: MenuPanel.inset, y: y, width: width - 2 * MenuPanel.inset, height: row.frame.height)
            content.stack.addSubview(row)
            y += row.frame.height
        }
        panel.contentView = content

        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        let maxX = (screen?.visibleFrame.maxX ?? anchor.maxX) - 6
        let x = min(anchor.minX, maxX - width)
        panel.setFrame(NSRect(x: x, y: anchor.minY - 4 - height, width: width, height: height), display: true)
    }

    /// The user's own click anywhere else closes the panel, like a menu. Clicks other apps post
    /// (Hidden Bar's repeat) do not.
    private func watchClicksOutside() {
        let kinds: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: kinds, handler: { [weak self] event in
            guard ClickAreaView.isFromUser(event) else { return }
            MainActor.assumeIsolated { self?.close() }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: kinds, handler: { [weak self] event in
            // Clicks in our own windows: the panel handles its rows; the click area toggles itself.
            if event.window !== self?.panel, !(event.window?.contentView is ClickAreaView) { self?.close() }
            return event
        }) { monitors.append(local) }
    }
}

/// A borderless panel that can take Esc without activating Clock Plus.
final class MenuPanel: NSPanel {
    static let inset: CGFloat = 5
    var onEscape: () -> Void = {}

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape() }
}

/// The menu's material and rounded corners.
final class MenuPanelContent: NSVisualEffectView {
    let stack = FlippedView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        material = .menu
        state = .active
        blendingMode = .behindWindow
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.separatorColor.cgColor
        stack.frame = bounds
        stack.autoresizingMask = [.width, .height]
        addSubview(stack)
    }

    required init?(coder: NSCoder) { fatalError("MenuPanelContent is not used from a nib") }
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

/// One menu item: highlight on hover, the item's tooltip after a moment, choose on click.
final class MenuRowView: NSView {
    private static let height: CGFloat = 24
    private static let textInset: CGFloat = 9
    private let item: NSMenuItem
    private let tooltip: MenuTooltip
    private let onPick: (NSMenuItem) -> Void
    private var isHighlighted = false { didSet { needsDisplay = true } }

    init(item: NSMenuItem, tooltip: MenuTooltip, onPick: @escaping (NSMenuItem) -> Void) {
        self.item = item
        self.tooltip = tooltip
        self.onPick = onPick
        super.init(frame: NSRect(x: 0, y: 0, width: 100, height: Self.height))
    }

    required init?(coder: NSCoder) { fatalError("MenuRowView is not used from a nib") }

    var preferredWidth: CGFloat { ceil(title(highlighted: false).size().width) + 2 * Self.textInset }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) {
        guard item.isEnabled else { return }
        isHighlighted = true
        if let text = item.toolTip { tooltip.schedule(text) }
    }

    override func mouseExited(with event: NSEvent) {
        isHighlighted = false
        tooltip.hide()
    }

    override func mouseUp(with event: NSEvent) {
        guard item.isEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        onPick(item)
    }

    override func draw(_ dirtyRect: NSRect) {
        if isHighlighted {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        }
        let text = title(highlighted: isHighlighted)
        let size = text.size()
        text.draw(with: NSRect(x: Self.textInset, y: (bounds.height - size.height) / 2,
                               width: bounds.width - 2 * Self.textInset, height: size.height),
                  options: [.usesLineFragmentOrigin])
    }

    /// The item's title as the menu would draw it: label colour where none is set, secondary for
    /// disabled items, white on the highlight.
    private func title(highlighted: Bool) -> NSAttributedString {
        let base: NSColor = item.isEnabled ? .labelColor : .tertiaryLabelColor
        let text = NSMutableAttributedString(attributedString: item.attributedTitle
            ?? NSAttributedString(string: item.title, attributes: [.font: NSFont.menuFont(ofSize: 0)]))
        let all = NSRange(location: 0, length: text.length)
        if highlighted {
            text.addAttribute(.foregroundColor, value: NSColor.selectedMenuItemTextColor, range: all)
        } else {
            text.enumerateAttribute(.foregroundColor, in: all) { value, range, _ in
                if value == nil { text.addAttribute(.foregroundColor, value: base, range: range) }
            }
        }
        return text
    }
}

final class MenuSeparatorView: NSView {
    init() { super.init(frame: NSRect(x: 0, y: 0, width: 100, height: 11)) }
    required init?(coder: NSCoder) { fatalError("MenuSeparatorView is not used from a nib") }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.separatorColor.setFill()
        NSRect(x: 9, y: bounds.midY, width: bounds.width - 18, height: 1).fill()
    }
}

/// The item tooltip, shown after a short hover like the system tooltip; a plain panel, as
/// system tooltips do not appear for an app that is not active.
@MainActor
final class MenuTooltip {
    private var panel: NSPanel?
    private var pending: DispatchWorkItem?

    func schedule(_ text: String) {
        hide()
        let work = DispatchWorkItem { [weak self] in self?.show(text) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    func hide() {
        pending?.cancel()
        pending = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func show(_ text: String) {
        let label = NSTextField(labelWithString: text)
        label.font = .toolTipsFont(ofSize: 0)
        label.textColor = .labelColor
        let size = label.fittingSize
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: size.width + 16, height: size.height + 10),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let background = NSVisualEffectView(frame: panel.contentLayoutRect)
        background.material = .toolTip
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 6
        label.frame = NSRect(x: 8, y: 5, width: size.width, height: size.height)
        background.addSubview(label)
        panel.contentView = background
        let mouse = NSEvent.mouseLocation
        panel.setFrameTopLeftPoint(NSPoint(x: mouse.x + 8, y: mouse.y - 18))
        panel.orderFrontRegardless()
        self.panel = panel
    }
}
