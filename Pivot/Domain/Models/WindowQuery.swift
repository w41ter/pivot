import Foundation

enum QueryCommand: Equatable {
    case win
    case app
    case settings
    case runtime
    case unknown(String)

    var rawValue: String {
        switch self {
        case .win:
            return "/win"
        case .app:
            return "/app"
        case .settings:
            return "/settings"
        case .runtime:
            return "/runtime"
        case let .unknown(command):
            return command
        }
    }
}

struct WindowQuery: Equatable {
    let command: QueryCommand
    let terms: [String]
    let app: String?
    let title: String?
    let screen: String?
    let isValid: Bool
    let raw: String

    static let empty = WindowQuery(
        command: .win,
        terms: [],
        app: nil,
        title: nil,
        screen: nil,
        isValid: true,
        raw: ""
    )

    var rawValue: String { raw }
    var appName: String? { app }
    var isAppQuery: Bool { command == .app && isValid }
    var isWindowQuery: Bool { command == .win && isValid }
    var opensSettings: Bool { command == .settings && isValid }
    var opensRuntime: Bool { command == .runtime && isValid }
    var isUnknownCommand: Bool {
        if case .unknown = command {
            return true
        }

        return false
    }
}
