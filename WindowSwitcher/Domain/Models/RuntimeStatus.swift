import Foundation

enum RuntimeStatus: Equatable, Sendable {
    case disabled
    case stopped(scriptFilePath: String?)
    case loading(scriptFilePath: String)
    case running(scriptFilePath: String)
    case failed(scriptFilePath: String?, error: RuntimeLoadError)

    var displayName: String {
        switch self {
        case .disabled:
            "Disabled"
        case .stopped:
            "Stopped"
        case .loading:
            "Loading"
        case .running:
            "Running"
        case .failed:
            "Failed"
        }
    }

    var scriptFilePath: String? {
        switch self {
        case .disabled:
            nil
        case .stopped(let scriptFilePath):
            scriptFilePath
        case .loading(let scriptFilePath):
            scriptFilePath
        case .running(let scriptFilePath):
            scriptFilePath
        case .failed(let scriptFilePath, _):
            scriptFilePath
        }
    }
}
