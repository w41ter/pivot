import CoreGraphics
import Foundation

struct WindowID: RawRepresentable, Hashable, Codable, Sendable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }
}

struct WindowPlatformReference: Hashable {
    let axWindowID: String
    let pid: pid_t
    let windowIndex: Int
}

struct WindowRecord: Identifiable, Equatable, Hashable {
    let id: WindowID
    let platformRef: WindowPlatformReference
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let title: String
    let isMinimized: Bool
    let frame: CGRect?
    let screen: ScreenDescriptor?
    let workingDir: String?

    init(
        id: WindowID? = nil,
        platformRef: WindowPlatformReference,
        pid: pid_t,
        appName: String,
        bundleID: String?,
        title: String,
        isMinimized: Bool,
        frame: CGRect?,
        screen: ScreenDescriptor?,
        workingDir: String? = nil
    ) {
        self.id = id ?? WindowID(rawValue: platformRef.axWindowID)
        self.platformRef = platformRef
        self.pid = pid
        self.appName = appName
        self.bundleID = bundleID
        self.title = title
        self.isMinimized = isMinimized
        self.frame = frame
        self.screen = screen
        self.workingDir = workingDir
    }

    var windowIndex: Int { platformRef.windowIndex }

    var screenName: String {
        guard let screen else {
            return "Unknown Display"
        }

        return "\(screen.name) (Display \(screen.index))"
    }

    var workingDirectory: String? { workingDir }
}
