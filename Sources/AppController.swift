import AppKit

/// Keeps the running app in line with the settings (language, clock format, tick rate, how
/// Clock Plus opens) and decides what a click does: the zones menu, or the settings window
/// with ⌥ or from the icon.
@MainActor
final class AppController: MenuActions, SettingsActions {
    private let store: ConfigStore
    private let zones: ZoneStore
    private let renamer: ZoneRenaming
    private let search: TimeZoneSearch
    private let catalog: LanguageCatalog
    private let localizer: Localizer
    private let statusItem: StatusItemController
    private let ticker: ClockTicker
    private let menuBuilder: MenuBuilder
    private let overlay: SystemClockOverlay
    private let settingsModel: SettingsModel
    private let settingsWindow: SettingsWindowController
    private var addPanel: AddZonePanelController?
    private var setupWindow: SetupWindowController?
    private var formatter: ClockFormatting
    private let hiddenBar: HiddenBarMonitor
    private let menuPanel = MenuPanelController()
    private var waitingForHiddenBar = false

    init(store: ConfigStore, zones: ZoneStore, renamer: ZoneRenaming, search: TimeZoneSearch,
         catalog: LanguageCatalog, localizer: Localizer, statusItem: StatusItemController, ticker: ClockTicker,
         menuBuilder: MenuBuilder, overlay: SystemClockOverlay, settingsModel: SettingsModel, hiddenBar: HiddenBarMonitor) {
        self.hiddenBar = hiddenBar
        self.store = store
        self.zones = zones
        self.renamer = renamer
        self.search = search
        self.catalog = catalog
        self.localizer = localizer
        self.statusItem = statusItem
        self.ticker = ticker
        self.menuBuilder = menuBuilder
        self.overlay = overlay
        self.settingsModel = settingsModel
        settingsWindow = SettingsWindowController(model: settingsModel, store: store)
        formatter = ClockFormatter(locale: localizer.locale, style: store.document.settings.clockStyle)
    }

    func start() {
        menuBuilder.actions = self
        settingsModel.actions = self
        ticker.onTick = { [weak self] date in self?.showClock(at: date) }
        store.observe { [weak self] in self?.applySettings() }
        statusItem.onClick = { [weak self] in self?.statusItemClicked() }
        overlay.onClick = { [weak self] area in self?.systemClockClicked(area) }
        applySettings()
        ticker.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [statusItem] in statusItem.logPlacement() }
        if !store.document.settings.setupCompleted { showSetup() }
    }

    // MARK: Opening

    /// The own clock opens the zones menu; the icon (via the macOS clock) and ⌥-click open settings.
    private func statusItemClicked() {
        if store.document.settings.openViaSystemClock || NSEvent.modifierFlags.contains(.option) {
            showSettings()
        } else {
            statusItem.popUp(menuBuilder.makeMenu())
        }
    }

    /// A click on the time of the macOS clock: the zones menu, or settings with ⌥.
    /// While Hidden Bar runs, a real menu is closed by its work, so the panel or the wait is used.
    private func systemClockClicked(_ area: ClickAreaView) {
        if NSEvent.modifierFlags.contains(.option) {
            showSettings()
            return
        }
        guard hiddenBar.isRunning else {
            showMenu(below: area)
            return
        }
        switch store.document.settings.hiddenBarMode {
        case .panel: togglePanel(below: area)
        case .wait: showMenuAfterHiddenBar(below: area)
        }
    }

    private func showMenu(below area: ClickAreaView) {
        area.isHighlighted = true
        menuBuilder.popUp(below: area)   // returns when the menu closes
        area.isHighlighted = false
    }

    private func togglePanel(below area: ClickAreaView) {
        if menuPanel.isOpen {
            menuPanel.close()
            return
        }
        guard let window = area.window else { return }
        area.isHighlighted = true
        menuPanel.onClose = { [weak area] in area?.isHighlighted = false }
        menuPanel.show(below: window.frame) { [menuBuilder] in menuBuilder.makeMenu() }
    }

    /// Opens the real menu once Hidden Bar has expanded, repeated the click and come to the
    /// front, so none of that closes it. Falls back after a moment if Hidden Bar does nothing.
    private func showMenuAfterHiddenBar(below area: ClickAreaView) {
        guard !waitingForHiddenBar else { return }
        waitingForHiddenBar = true
        area.isHighlighted = true
        var opened = false
        let open = { [weak self, weak area] in
            guard !opened, let self, let area else { return }
            opened = true
            self.waitingForHiddenBar = false
            self.hiddenBar.onActivate = nil
            self.showMenu(below: area)
        }
        hiddenBar.onActivate = { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { open() } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { open() }
    }

    /// Also used when Clock Plus is opened again from Spotlight or the Applications folder.
    func showSettings() {
        settingsWindow.show()
    }

    private func showSetup() {
        let setup = SetupWindowController(setup: SetupModel(settings: settingsModel, search: search))
        setup.onClose = { [weak self] in self?.setupWindow = nil }
        setupWindow = setup
        setup.show()
    }

    // MARK: Settings

    private func applySettings() {
        let settings = store.document.settings
        localizer.setLanguage(catalog.resolve(chosen: settings.language))
        formatter = ClockFormatter(locale: localizer.locale, style: settings.clockStyle)
        // With the icon there is no text to keep up to date each second.
        ticker.granularity = settings.showSeconds && !settings.openViaSystemClock ? .second : .minute
        overlay.locator.rightInset = settings.systemClockInset
        overlay.showsArea = settings.showClickArea
        overlay.isEnabled = settings.openViaSystemClock
        overlay.update()
        showClock(at: Date())
        Log.config.notice("Applied settings: language \(self.localizer.languageCode, privacy: .public), via macOS clock \(settings.openViaSystemClock, privacy: .public)")
    }

    private func showClock(at date: Date) {
        if store.document.settings.openViaSystemClock {
            statusItem.showIcon()
            overlay.update()   // follows changes to the macOS clock's own settings
        } else {
            statusItem.show(formatter.menuBarText(for: date))
        }
        menuBuilder.refreshZoneRows(at: date)
        menuPanel.refresh()
    }

    // MARK: MenuActions, SettingsActions

    func addZone() {
        addPanel?.close()
        let panel = AddZonePanelController(search: search, localizer: localizer) { [weak self] result in
            self?.zones.add(Zone(result: result))
        }
        panel.onClose = { [weak self, weak panel] in
            if self?.addPanel === panel { self?.addPanel = nil }
        }
        addPanel = panel
        panel.show()
    }

    func renameZone(at index: Int) {
        guard zones.zones.indices.contains(index) else { return }
        if case .renamed(let name) = renamer.askName(for: zones.zones[index]) {
            zones.rename(at: index, to: name)
        }
    }

    func quit() {
        NSApp.terminate(nil)
    }
}
