import OSLog

enum AppLogger {
    static let subsystem = Bundle.main.bundleIdentifier ?? "com.patrick.WindowSwitcher"

    static let app = Logger(subsystem: subsystem, category: "app")
    static let lifecycle = Logger(subsystem: subsystem, category: "lifecycle")
    static let coordination = Logger(subsystem: subsystem, category: "coordination")
    static let ui = Logger(subsystem: subsystem, category: "ui")
    static let platform = Logger(subsystem: subsystem, category: "platform")
    static let runtime = Logger(subsystem: subsystem, category: "runtime")
}
