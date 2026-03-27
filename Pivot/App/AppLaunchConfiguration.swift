import Foundation

struct AppLaunchConfiguration: Equatable {
    static let debugWindowArgument = "--debug-window"
    static let debugWindowEnvironmentKey = "PIVOT_DEBUG_WINDOW"
    static let legacyDebugWindowEnvironmentKey = "WINDOW_SWITCHER_DEBUG_WINDOW"

    let showsDebugWindow: Bool

    init(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        let hasDebugArgument = arguments.contains(Self.debugWindowArgument)
        let hasDebugEnvironment = Self.isTruthy(environment[Self.debugWindowEnvironmentKey])
            || Self.isTruthy(environment[Self.legacyDebugWindowEnvironmentKey])
        self.showsDebugWindow = hasDebugArgument || hasDebugEnvironment
    }

    private static func isTruthy(_ value: String?) -> Bool {
        guard let value else { return false }

        switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "1", "true", "yes", "y", "on":
            return true
        default:
            return false
        }
    }
}
