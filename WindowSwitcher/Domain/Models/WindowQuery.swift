import Foundation

struct WindowQuery: Equatable {
    var rawValue: String
    var command: String
    var terms: [String]
    var appName: String?
    var title: String?
    var screen: String?

    static let empty = WindowQuery(
        rawValue: "",
        command: "/win",
        terms: [],
        appName: nil,
        title: nil,
        screen: nil
    )
}
