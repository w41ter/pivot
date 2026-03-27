import Foundation

enum RuntimeLoadError: Error, Equatable, Sendable {
    case missingScriptFilePath
    case invalidScriptFilePath(String)
    case loadFailed(message: String)

    var displayName: String {
        switch self {
        case .missingScriptFilePath:
            "Missing Script File"
        case .invalidScriptFilePath:
            "Invalid Script File"
        case .loadFailed:
            "Runtime Load Failed"
        }
    }

    var message: String {
        switch self {
        case .missingScriptFilePath:
            "Enable runtime after choosing a script file."
        case .invalidScriptFilePath(let path):
            "The configured runtime script path is invalid: \(path)"
        case .loadFailed(let message):
            message
        }
    }
}
