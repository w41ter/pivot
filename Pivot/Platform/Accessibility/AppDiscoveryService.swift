import AppKit
import Foundation

protocol AppDiscovering: AnyObject {
    func snapshotApps() -> [AppRecord]
}

final class AppDiscoveryService: AppDiscovering {
    private let workspace: NSWorkspace
    private let ownBundleIdentifier: String?

    init(
        workspace: NSWorkspace = .shared,
        ownBundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) {
        self.workspace = workspace
        self.ownBundleIdentifier = ownBundleIdentifier
    }

    func snapshotApps() -> [AppRecord] {
        workspace.runningApplications
            .filter(shouldInspect)
            .map { app in
                AppRecord(
                    pid: app.processIdentifier,
                    appName: app.localizedName ?? app.bundleIdentifier ?? "Unknown App",
                    bundleID: app.bundleIdentifier,
                    activationPolicy: app.activationPolicy,
                    isActive: app.isActive
                )
            }
    }

    private func shouldInspect(_ app: NSRunningApplication) -> Bool {
        guard app.isTerminated == false else { return false }
        guard app.activationPolicy != .prohibited else { return false }
        guard app.processIdentifier > 0 else { return false }

        if let ownBundleIdentifier, app.bundleIdentifier == ownBundleIdentifier {
            return false
        }

        return true
    }
}