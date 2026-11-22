import Foundation

/// Value object for the central config.json, which scripts/build.sh bundles into the app.
/// The product name only ever comes from here.
struct AppConfig: Decodable {
    struct Update: Decodable {
        let publicKey: String
    }

    let appName: String
    let version: String
    let repository: String
    let update: Update

    /// Sparkle runs only with an EdDSA public key; without one the app never trusts a feed.
    var updatesEnabled: Bool { !update.publicKey.isEmpty }
}

protocol ConfigLoading {
    func load() throws -> AppConfig
}

struct BundleConfigLoader: ConfigLoading {
    let bundle: Bundle
    init(bundle: Bundle = .main) { self.bundle = bundle }

    func load() throws -> AppConfig {
        guard let url = bundle.url(forResource: "config", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(AppConfig.self, from: Data(contentsOf: url))
    }
}
