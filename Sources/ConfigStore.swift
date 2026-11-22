import Foundation

/// Holds the user's zones and settings in memory, saves every change and tells observers about it.
@MainActor
final class ConfigStore {
    private let repository: ConfigRepository
    private(set) var document: ConfigDocument
    private var observers: [() -> Void] = []

    init(repository: ConfigRepository) {
        self.repository = repository
        document = repository.load()
    }

    func observe(_ handler: @escaping () -> Void) {
        observers.append(handler)
    }

    func update(_ change: (inout ConfigDocument) -> Void) {
        var next = document
        change(&next)
        guard next != document else { return }
        document = next
        repository.save(document)
        observers.forEach { $0() }
    }
}
