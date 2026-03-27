import Foundation

struct RuntimeSettings: Codable, Equatable, Sendable {
    var isEnabled: Bool
    var scriptFilePath: String?
    var autoReload: Bool
    var showConsoleLogs: Bool

    static let `default` = RuntimeSettings(
        isEnabled: false,
        scriptFilePath: nil,
        autoReload: true,
        showConsoleLogs: true
    )

    var normalizedScriptFilePath: String? {
        guard let scriptFilePath else { return nil }
        let trimmedPath = scriptFilePath.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedPath.isEmpty ? nil : trimmedPath
    }
}
