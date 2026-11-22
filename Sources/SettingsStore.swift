import Foundation

/// Changes the user's settings; the ConfigStore saves them and notifies the app.
@MainActor
final class SettingsStore {
    private let store: ConfigStore

    init(store: ConfigStore) { self.store = store }

    var settings: Settings { store.document.settings }

    func set<Value>(_ key: WritableKeyPath<Settings, Value>, _ value: Value) {
        store.update { $0.settings[keyPath: key] = value }
    }

    func setLanguage(_ code: String) {
        set(\.language, code)
    }
}
