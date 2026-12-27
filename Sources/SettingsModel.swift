import SwiftUI

/// What the settings window and the setup ask the app to do.
@MainActor
protocol SettingsActions: AnyObject {
    func addZone()
    func renameZone(at index: Int)
    func quit()
}

/// The bridge between the stores and the SwiftUI views of the settings window and the setup.
/// Every change in the stores (also a new language) redraws the views.
@MainActor
final class SettingsModel: ObservableObject {
    weak var actions: SettingsActions?
    let appName: String
    let version: String
    let repository: String
    let catalog: LanguageCatalog
    private let localizer: Localizing
    private let settingsStore: SettingsStore
    private let zoneStore: ZoneStore
    private let updater: UpdaterService
    private let loginItem: LoginItemManaging
    private let hiddenBar: HiddenBarMonitor

    init(config: AppConfig, catalog: LanguageCatalog, localizer: Localizing, store: ConfigStore,
         settings: SettingsStore, zones: ZoneStore, updater: UpdaterService, loginItem: LoginItemManaging,
         hiddenBar: HiddenBarMonitor) {
        self.hiddenBar = hiddenBar
        appName = config.appName
        version = config.version
        repository = config.repository
        self.catalog = catalog
        self.localizer = localizer
        settingsStore = settings
        zoneStore = zones
        self.updater = updater
        self.loginItem = loginItem
        store.observe { [weak self] in self?.objectWillChange.send() }
        hiddenBar.onChange = { [weak self] in self?.objectWillChange.send() }
    }

    func t(_ key: String, _ args: [String: String] = [:]) -> String { localizer.t(key, args) }

    // MARK: General

    var settings: Settings { settingsStore.settings }
    var languageCode: String { localizer.languageCode }
    var locale: Locale { localizer.locale }

    func binding(_ key: WritableKeyPath<Settings, Bool>) -> Binding<Bool> {
        Binding(get: { self.settings[keyPath: key] }, set: { self.settingsStore.set(key, $0) })
    }

    var language: Binding<String> {
        Binding(get: { self.languageCode }, set: { self.settingsStore.setLanguage($0) })
    }

    var launchAtLogin: Binding<Bool> {
        Binding(get: { self.loginItem.isEnabled }, set: { self.loginItem.setEnabled($0); self.objectWillChange.send() })
    }

    /// For the language list in the setup.
    var languageSelection: Binding<String?> {
        Binding(get: { self.languageCode }, set: { if let code = $0 { self.settingsStore.setLanguage(code) } })
    }

    func setLaunchAtLogin(_ enabled: Bool) { loginItem.setEnabled(enabled) }

    func finishSetup(openViaSystemClock: Bool) {
        settingsStore.set(\.openViaSystemClock, openViaSystemClock)
        settingsStore.set(\.setupCompleted, true)
    }

    /// The setup was closed before Done: keep the defaults, do not show it again.
    func skipSetup() {
        settingsStore.set(\.setupCompleted, true)
    }

    func quit() { actions?.quit() }

    // MARK: Hidden Bar

    var hiddenBarRunning: Bool { hiddenBar.isRunning }

    var hiddenBarMode: Binding<HiddenBarMode> {
        Binding(get: { self.settings.hiddenBarMode }, set: { self.settingsStore.set(\.hiddenBarMode, $0) })
    }

    // MARK: Time zones

    var zones: [Zone] { zoneStore.zones }
    /// The selected row in Settings › Time Zones (here, as SwiftUI's @State needs Xcode's macros).
    @Published var zoneSelection: Int?

    func contains(_ result: TimeZoneSearchResult) -> Bool {
        zones.contains(Zone(result: result))
    }

    func add(_ result: TimeZoneSearchResult) { zoneStore.add(Zone(result: result)) }
    func addZone() { actions?.addZone() }
    func renameZone(at index: Int) { actions?.renameZone(at: index) }
    func removeZone(at index: Int) { zoneStore.remove(at: index) }
    func moveZones(from source: IndexSet, to destination: Int) { zoneStore.move(fromOffsets: source, toOffset: destination) }

    /// The local time there and the difference with here, e.g. ("19:00", "+6u").
    func timeAndOffset(of zone: Zone, at date: Date) -> (time: String, offset: String) {
        let timeZone = TimeZone(identifier: zone.timeZone) ?? .current
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(settings.use24Hour ? "Hmm" : "hmm")
        let minutes = (timeZone.secondsFromGMT(for: date) - TimeZone.current.secondsFromGMT(for: date)) / 60
        return (formatter.string(from: date), t("offset.short", ["offset": OffsetFormatter.signed(minutes: minutes)]))
    }

    /// Offset text for a search result, against the local time now.
    func offset(of result: TimeZoneSearchResult) -> String {
        timeAndOffset(of: Zone(timeZone: result.timeZone), at: Date()).offset
    }

    // MARK: Updates

    var updatesAvailable: Bool { updater.isAvailable }
    var canCheckForUpdates: Bool { updater.canCheckForUpdates }

    var automaticUpdates: Binding<Bool> {
        Binding(get: { self.updater.automaticallyChecks },
                set: { self.updater.automaticallyChecks = $0; self.objectWillChange.send() })
    }

    var lastCheck: String {
        guard let date = updater.lastCheckDate else { return t("updates.never") }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    func checkForUpdates() { updater.checkForUpdates() }

    var repositoryURL: URL? { URL(string: "https://github.com/\(repository)") }
}
