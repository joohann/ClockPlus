import OSLog

/// Diagnostics only. View with: log stream --predicate 'subsystem == "<bundleId>"'
enum Log {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "app"
    static let app = Logger(subsystem: subsystem, category: "app")
    static let i18n = Logger(subsystem: subsystem, category: "i18n")
    static let clock = Logger(subsystem: subsystem, category: "clock")
    static let config = Logger(subsystem: subsystem, category: "config")
}
