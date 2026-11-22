import Foundation

/// One entry of Resources/cities.json: a well-known city or alias for an IANA zone.
struct CityEntry: Decodable {
    let name: String
    let timeZone: String
    let aliases: [String]?
}

struct TimeZoneSearchResult: Hashable {
    let name: String       // "Bali"
    let timeZone: String   // "Asia/Makassar"
}

extension Zone {
    /// Keeps the searched name only when it differs from the city in the IANA id.
    init(result: TimeZoneSearchResult) {
        self.init(timeZone: result.timeZone, name: nil)
        if result.name != cityName { name = result.name }
    }
}

/// Searches all IANA zones plus the bundled cities, ignoring case and accents
/// ("sao" finds "São Paulo", "st john" finds "St. John’s", "bali" finds Asia/Makassar).
final class TimeZoneSearch {
    private struct Candidate {
        let result: TimeZoneSearchResult
        let names: [String]   // normalized: name first, then aliases
        let identifier: String
        let isCity: Bool      // from cities.json; ranks above the bare IANA list
    }

    private let candidates: [Candidate]
    private let limit: Int

    init(cities: [CityEntry], identifiers: [String] = TimeZone.knownTimeZoneIdentifiers, limit: Int = 60) {
        self.limit = limit
        var list: [Candidate] = []
        var seen = Set<String>()
        func add(_ name: String, _ zone: String, aliases: [String], isCity: Bool) {
            let key = Self.normalize(name) + "|" + zone
            guard TimeZone(identifier: zone) != nil, seen.insert(key).inserted else { return }
            list.append(Candidate(result: TimeZoneSearchResult(name: name, timeZone: zone),
                                  names: ([name] + aliases).map(Self.normalize),
                                  identifier: Self.normalize(zone), isCity: isCity))
        }
        for city in cities {
            if TimeZone(identifier: city.timeZone) == nil {
                Log.app.error("cities.json: unknown time zone \(city.timeZone, privacy: .public)")
            }
            add(city.name, city.timeZone, aliases: city.aliases ?? [], isCity: true)
        }
        // The bare IANA list, minus cities already known by name or alias ("Kiev" next to "Kyiv").
        // "Etc/GMT+5" means UTC−5; too confusing to offer.
        let cityNames = Set(list.flatMap(\.names))
        for identifier in identifiers where !identifier.hasPrefix("Etc/") {
            let city = Zone(timeZone: identifier).cityName
            if cityNames.contains(Self.normalize(city)) { continue }
            add(city, identifier, aliases: [], isCity: false)
        }
        candidates = list
    }

    static func loadCities(from url: URL?) -> [CityEntry] {
        guard let url else {
            Log.app.error("cities.json is missing from the bundle")
            return []
        }
        do {
            return try JSONDecoder().decode([CityEntry].self, from: Data(contentsOf: url))
        } catch {
            Log.app.error("cities.json is invalid: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// Without a query: the bundled cities by name. With one: best matches first.
    func search(_ query: String) -> [TimeZoneSearchResult] {
        let needle = Self.normalize(query)
        guard !needle.isEmpty else {
            return candidates.filter(\.isCity)
                .sorted { $0.result.name.localizedStandardCompare($1.result.name) == .orderedAscending }
                .map(\.result)
        }
        return candidates
            .compactMap { candidate in score(candidate, needle).map { (candidate, $0) } }
            .sorted { a, b in
                if a.1 != b.1 { return a.1 < b.1 }
                if a.0.isCity != b.0.isCity { return a.0.isCity }
                return a.0.result.name.localizedStandardCompare(b.0.result.name) == .orderedAscending
            }
            .prefix(limit)
            .map(\.0.result)
    }

    /// Lower is better; nil means no match.
    private func score(_ candidate: Candidate, _ needle: String) -> Int? {
        let name = candidate.names[0]
        let aliases = candidate.names.dropFirst()
        if name == needle || aliases.contains(needle) { return 0 }
        if name.hasPrefix(needle) { return 1 }
        if aliases.contains(where: { $0.hasPrefix(needle) }) { return 2 }
        let words = candidate.names.flatMap { $0.split(separator: " ") }
        if words.contains(where: { $0.hasPrefix(needle) }) { return 3 }
        // The IANA id only for queries that look like one ("asia/jak"), else every
        // city in America/New_York would match "new york".
        if needle.contains("/"), candidate.identifier.contains(needle) { return 4 }
        return nil
    }

    /// Case, accent and width folded; "_" and "-" become spaces; "." "," and apostrophes go.
    static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
        var out = ""
        for character in folded {
            switch character {
            case "_", "-": out.append(" ")
            case ".", ",", "'", "’": continue
            default: out.append(character)
            }
        }
        return out.split(separator: " ").joined(separator: " ")
    }
}
