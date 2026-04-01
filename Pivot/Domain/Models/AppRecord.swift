import AppKit
import Foundation

struct AppID: RawRepresentable, Hashable, Codable, Sendable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = rawValue
    }
}

struct AppRecord: Identifiable, Equatable, Hashable {
    let id: AppID
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let activationPolicy: NSApplication.ActivationPolicy
    let isActive: Bool

    init(
        pid: pid_t,
        appName: String,
        bundleID: String?,
        activationPolicy: NSApplication.ActivationPolicy,
        isActive: Bool
    ) {
        self.pid = pid
        self.appName = appName
        self.bundleID = bundleID
        self.activationPolicy = activationPolicy
        self.isActive = isActive
        self.id = AppID(rawValue: bundleID ?? "pid:\(pid)")
    }
}