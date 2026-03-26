import CoreGraphics
import Foundation

struct WindowRecord: Identifiable, Equatable {
    let id: UUID
    let pid: pid_t
    let windowIndex: Int
    let bundleID: String?
    let appName: String
    let title: String
    let frame: CGRect?
    let screenName: String
    let isMinimized: Bool
    let workingDirectory: String?

    init(
        id: UUID = UUID(),
        pid: pid_t,
        windowIndex: Int,
        bundleID: String?,
        appName: String,
        title: String,
        frame: CGRect?,
        screenName: String,
        isMinimized: Bool,
        workingDirectory: String? = nil
    ) {
        self.id = id
        self.pid = pid
        self.windowIndex = windowIndex
        self.bundleID = bundleID
        self.appName = appName
        self.title = title
        self.frame = frame
        self.screenName = screenName
        self.isMinimized = isMinimized
        self.workingDirectory = workingDirectory
    }
}
