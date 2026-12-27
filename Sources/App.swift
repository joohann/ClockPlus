import AppKit

/// Entry point and composition root: creates the services and wires them together.
/// No Dock icon (LSUIElement); the menu bar, the settings window and the first-run setup.
@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: AppController?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config: AppConfig
        do {
            config = try BundleConfigLoader().load()
        } catch {
            // config.json is copied in by scripts/build.sh; without it the bundle is broken.
            Log.app.fault("Bundled config.json is missing or invalid: \(error.localizedDescription, privacy: .public)")
            NSApp.terminate(nil)
            return
        }

        let store = ConfigStore(repository: UserDefaultsConfigRepository())
        let catalog = LanguageCatalog(directory: Bundle.main.resourceURL!.appendingPathComponent("lang"))
        let localizer = Localizer(catalog: catalog, languageCode: catalog.resolve(chosen: store.document.settings.language))
        let settings = SettingsStore(store: store)
        let zones = ZoneStore(store: store)
        let hiddenBar = HiddenBarMonitor()

        let controller = AppController(
            store: store,
            zones: zones,
            renamer: RenameZonePrompt(localizer: localizer),
            search: TimeZoneSearch(cities: TimeZoneSearch.loadCities(
                from: Bundle.main.url(forResource: "cities", withExtension: "json"))),
            catalog: catalog,
            localizer: localizer,
            statusItem: StatusItemController(accessibilityTitle: config.appName),
            ticker: ClockTicker(granularity: .second),
            menuBuilder: MenuBuilder(appName: config.appName, settings: settings, zones: zones, localizer: localizer),
            overlay: SystemClockOverlay(),
            settingsModel: SettingsModel(
                config: config, catalog: catalog, localizer: localizer, store: store, settings: settings,
                zones: zones, updater: config.updatesEnabled ? SparkleUpdater() : NoUpdates(), loginItem: LoginItem(),
                hiddenBar: hiddenBar),
            hiddenBar: hiddenBar)
        controller.start()
        self.controller = controller
    }

    /// Opening Clock Plus again (Spotlight, Applications) shows the settings window, so the app
    /// can always be reached, even when its menu bar item is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.showSettings()
        return false
    }
}
