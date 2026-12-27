import Foundation

/// Loads and saves the user's zones and settings.
protocol ConfigRepository: AnyObject {
    func load() -> ConfigDocument
    func save(_ document: ConfigDocument)
}

/// Stores everything in the app's UserDefaults, one key per setting plus "zones".
/// A missing or wrong value falls back to its default on its own; an unknown time zone is skipped.
final class UserDefaultsConfigRepository: ConfigRepository {
    private enum Key {
        static let zones = "zones"
        static let showSeconds = "showSeconds"
        static let showDate = "showDate"
        static let use24Hour = "use24Hour"
        static let showDay = "showDay"
        static let language = "language"
        static let openViaSystemClock = "openViaSystemClock"
        static let showClickArea = "showClickArea"
        static let systemClockInset = "systemClockInset"
        static let setupCompleted = "setupCompleted"
        static let hiddenBarMode = "hiddenBarMode"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func load() -> ConfigDocument {
        let d = Settings()
        func bool(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }
        var settings = Settings()
        settings.showSeconds = bool(Key.showSeconds, d.showSeconds)
        settings.showDate = bool(Key.showDate, d.showDate)
        settings.use24Hour = bool(Key.use24Hour, d.use24Hour)
        settings.showDay = bool(Key.showDay, d.showDay)
        settings.language = defaults.string(forKey: Key.language)
        settings.openViaSystemClock = bool(Key.openViaSystemClock, d.openViaSystemClock)
        settings.showClickArea = bool(Key.showClickArea, d.showClickArea)
        settings.systemClockInset = defaults.object(forKey: Key.systemClockInset) as? Double ?? d.systemClockInset
        settings.setupCompleted = bool(Key.setupCompleted, d.setupCompleted)
        settings.hiddenBarMode = defaults.string(forKey: Key.hiddenBarMode).flatMap(HiddenBarMode.init(rawValue:)) ?? d.hiddenBarMode

        let stored = defaults.array(forKey: Key.zones) as? [[String: String]] ?? []
        let zones = stored.compactMap { entry -> Zone? in
            guard let id = entry["timeZone"], TimeZone(identifier: id) != nil else {
                Log.config.error("Skipped an unknown time zone in the saved zones")
                return nil
            }
            return Zone(timeZone: id, name: entry["name"])
        }
        return ConfigDocument(zones: zones, settings: settings)
    }

    func save(_ document: ConfigDocument) {
        let s = document.settings
        defaults.set(s.showSeconds, forKey: Key.showSeconds)
        defaults.set(s.showDate, forKey: Key.showDate)
        defaults.set(s.use24Hour, forKey: Key.use24Hour)
        defaults.set(s.showDay, forKey: Key.showDay)
        defaults.set(s.language, forKey: Key.language)   // nil removes the key: follow macOS again
        defaults.set(s.openViaSystemClock, forKey: Key.openViaSystemClock)
        defaults.set(s.showClickArea, forKey: Key.showClickArea)
        defaults.set(s.systemClockInset, forKey: Key.systemClockInset)
        defaults.set(s.setupCompleted, forKey: Key.setupCompleted)
        defaults.set(s.hiddenBarMode.rawValue, forKey: Key.hiddenBarMode)
        defaults.set(document.zones.map { zone -> [String: String] in
            var entry = ["timeZone": zone.timeZone]
            if let name = zone.name { entry["name"] = name }
            return entry
        }, forKey: Key.zones)
    }
}
