import Foundation

struct WindowRecord: Identifiable, Equatable {
    let id: UUID
    let appName: String
    let title: String
    let screenName: String
    let isMinimized: Bool
    let workingDirectory: String?

    init(
        id: UUID = UUID(),
        appName: String,
        title: String,
        screenName: String,
        isMinimized: Bool,
        workingDirectory: String? = nil
    ) {
        self.id = id
        self.appName = appName
        self.title = title
        self.screenName = screenName
        self.isMinimized = isMinimized
        self.workingDirectory = workingDirectory
    }
}
