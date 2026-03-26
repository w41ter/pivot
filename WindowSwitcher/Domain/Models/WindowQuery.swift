import Foundation

enum QueryCommand: String, Equatable {
    case win = "/win"
    case settings = "/settings"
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
    var opensSettings: Bool { command == .settings && isValid }
}
