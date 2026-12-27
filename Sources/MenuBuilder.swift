import AppKit

/// What the menu can ask the app to do.
@MainActor
protocol MenuActions: AnyObject {
    func addZone()
    func showSettings()
    func quit()
}

/// Builds the menu: the time zones, then Settings… and Quit (no key equivalents shown).
/// Everything else lives in the settings window. It is rebuilt each time it opens, so it
/// always shows the current zones and language. While it is open, the zone times keep running.
@MainActor
final class MenuBuilder: NSObject, NSMenuDelegate {
    weak var actions: MenuActions?
    private let settings: SettingsStore
    private let zones: ZoneStore
    private let localizer: Localizing
    private let renderer = ZoneRowRenderer()
    private var zoneRows: [(item: NSMenuItem, zone: Zone)] = []
    private var otherTitles: [String] = []
    private var isOpen = false
    private let appName: String

    init(appName: String, settings: SettingsStore, zones: ZoneStore, localizer: Localizing) {
        self.appName = appName
        self.settings = settings
        self.zones = zones
        self.localizer = localizer
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        rebuild(menu)
        return menu
    }

    /// Pops the menu up under a view, such as the time of the macOS clock (SystemClockOverlay).
    func popUp(below view: NSView) {
        makeMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: -2), in: view)
    }

    /// Called on every clock tick; only does work while the menu is open.
    func refreshZoneRows(at date: Date) {
        guard isOpen, !zoneRows.isEmpty else { return }
        updateZoneRows(at: date)
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) { rebuild(menu) }
    func menuWillOpen(_ menu: NSMenu) { isOpen = true; Log.app.debug("Menu opened at \(ProcessInfo.processInfo.systemUptime, privacy: .public)") }
    func menuDidClose(_ menu: NSMenu) { isOpen = false; Log.app.debug("Menu closed at \(ProcessInfo.processInfo.systemUptime, privacy: .public)") }

    // MARK: Menu

    private func rebuild(_ menu: NSMenu) {
        menu.removeAllItems()
        let settingsTitle = localizer.t("menu.settings")
        let quitTitle = localizer.t("menu.quit", ["appName": appName])
        otherTitles = [settingsTitle, quitTitle]
        let list = zones.zones
        if list.isEmpty {
            zoneRows = []
            let empty = NSMenuItem(title: localizer.t("menu.noZones"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
            menu.addItem(ActionMenuItem(title: localizer.t("menu.addZone")) { [weak self] in self?.actions?.addZone() })
        } else {
            zoneRows = list.map { (item: NSMenuItem(title: "", action: nil, keyEquivalent: ""), zone: $0) }
            zoneRows.forEach { menu.addItem($0.item) }
            updateZoneRows(at: Date())
        }
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem(title: settingsTitle) { [weak self] in self?.actions?.showSettings() })
        menu.addItem(.separator())
        menu.addItem(ActionMenuItem(title: quitTitle) { [weak self] in self?.actions?.quit() })
    }

    private func updateZoneRows(at date: Date) {
        let current = settings.settings
        let formatter = ZoneInfoFormatter(localizer: localizer, use24Hour: current.use24Hour, showDay: current.showDay)
        let infos = zoneRows.map { formatter.info(for: $0.zone, at: date) }
        // The zone rows are at least as wide as the other items, so they set the menu's width
        // and the times end at its right edge.
        let titles = renderer.titles(for: infos, atLeastAsWideAs: otherTitles)
        for (row, (info, title)) in zip(zoneRows, zip(infos, titles)) {
            row.item.attributedTitle = title
            row.item.toolTip = info.tooltip
        }
    }
}
