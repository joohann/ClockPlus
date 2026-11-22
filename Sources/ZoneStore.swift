import Foundation

/// Adds, orders, renames and removes zones; the ConfigStore saves them and notifies the app.
@MainActor
final class ZoneStore {
    private let store: ConfigStore

    init(store: ConfigStore) { self.store = store }

    var zones: [Zone] { store.document.zones }

    func add(_ zone: Zone) {
        store.update { $0.zones.append(zone) }
    }

    /// Moves the zones at `source` so they land before `destination` (as a dragged list reports it).
    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        store.update { document in
            let moving = source.sorted().compactMap { document.zones.indices.contains($0) ? document.zones[$0] : nil }
            var rest = document.zones.enumerated().filter { !source.contains($0.offset) }.map(\.element)
            let target = destination - source.filter { $0 < destination }.count
            rest.insert(contentsOf: moving, at: min(max(target, 0), rest.count))
            document.zones = rest
        }
    }

    /// An empty name goes back to the city from the IANA id.
    func rename(at index: Int, to name: String?) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        store.update { document in
            guard document.zones.indices.contains(index) else { return }
            document.zones[index].name = (trimmed?.isEmpty ?? true) ? nil : trimmed
        }
    }

    func remove(at index: Int) {
        store.update { document in
            guard document.zones.indices.contains(index) else { return }
            document.zones.remove(at: index)
        }
    }
}
