import Foundation

struct UsageHistory: Codable, Equatable {
    var windows: [String: WindowUsageRecord]
    var queryPreferences: [String: String]

    static let empty = UsageHistory(windows: [:], queryPreferences: [:])
}

struct WindowUsageRecord: Codable, Equatable {
    let windowID: String
    let activationCount: Int
    let lastActivatedAt: Date
}
