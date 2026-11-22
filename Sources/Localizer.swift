import Foundation

/// One language the app can show, as found in Resources/lang/<code>.json.
struct Language: Equatable {
    let code: String        // file name, e.g. "nl"
    let nativeName: String  // "_name" in the file, e.g. "Nederlands"
}

/// All language files in Resources/lang. Adding a language means adding one file; no code change.
final class LanguageCatalog {
    static let nameKey = "_name"
    let fallbackCode: String
    private(set) var languages: [Language] = []
    private var tables: [String: [String: String]] = [:]

    init(directory: URL, fallbackCode: String = "en") {
        self.fallbackCode = fallbackCode
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "json" {
            let code = file.deletingPathExtension().lastPathComponent
            do {
                tables[code] = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))
            } catch {
                Log.i18n.error("Skipped \(file.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
        // The fallback language first, the others by their own name.
        languages = tables.map { Language(code: $0.key, nativeName: $0.value[Self.nameKey] ?? $0.key) }
            .sorted { a, b in
                if a.code == fallbackCode { return true }
                if b.code == fallbackCode { return false }
                return a.nativeName.localizedStandardCompare(b.nativeName) == .orderedAscending
            }
    }

    func table(for code: String) -> [String: String] { tables[code] ?? [:] }

    func contains(_ code: String) -> Bool { tables[code] != nil }

    /// The chosen language when its file exists, else the first macOS language that has one, else EN.
    func resolve(chosen: String?, preferred: [String] = Locale.preferredLanguages) -> String {
        if let chosen, contains(chosen) { return chosen }
        return preferredLanguage(for: preferred)
    }

    /// The first of the user's macOS languages that has a file, else the fallback.
    func preferredLanguage(for preferred: [String]) -> String {
        for identifier in preferred {
            let base = Locale(identifier: identifier).language.languageCode?.identifier ?? identifier
            if tables[base] != nil { return base }
        }
        return fallbackCode
    }
}

protocol Localizing: AnyObject {
    var languageCode: String { get }
    /// App language with the user's region, so formats follow macOS (en + NL gives "Sat 21 Nov").
    var locale: Locale { get }
    var isRightToLeft: Bool { get }
    /// Looks up a key; "{name}" placeholders are filled from `args`.
    func t(_ key: String, _ args: [String: String]) -> String
}

extension Localizing {
    func t(_ key: String) -> String { t(key, [:]) }
}

/// Texts from the chosen language file, falling back to EN per key when a key is missing or empty.
/// One shared instance; `setLanguage` switches it live, so every user sees the new language at once.
final class Localizer: Localizing {
    private let catalog: LanguageCatalog
    private let region: String?
    private(set) var languageCode = ""
    private(set) var locale = Locale.current
    private(set) var isRightToLeft = false
    private var table: [String: String] = [:]
    private let fallback: [String: String]

    init(catalog: LanguageCatalog, languageCode: String, region: String? = Locale.current.region?.identifier) {
        self.catalog = catalog
        self.region = region
        self.fallback = catalog.table(for: catalog.fallbackCode)
        setLanguage(languageCode)
    }

    func setLanguage(_ code: String) {
        guard code != languageCode else { return }
        languageCode = code
        table = catalog.table(for: code)
        locale = Locale(identifier: region.map { "\(code)_\($0)" } ?? code)
        isRightToLeft = Locale.Language(identifier: code).characterDirection == .rightToLeft
    }

    func t(_ key: String, _ args: [String: String]) -> String {
        var text = [table[key], fallback[key]].compactMap { $0 }.first { !$0.isEmpty } ?? key
        for (name, value) in args {
            text = text.replacingOccurrences(of: "{\(name)}", with: value)
        }
        return text
    }
}
