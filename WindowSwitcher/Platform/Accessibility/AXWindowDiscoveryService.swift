@preconcurrency import ApplicationServices
import AppKit
import CoreGraphics
import Foundation

protocol WindowDiscovering: AnyObject {
    func snapshotWindows() throws -> [DiscoveredWindow]
}

enum AXWindowDiscoveryError: Error {
    case accessibilityPermissionDenied
}

final class AXWindowDiscoveryService: WindowDiscovering {
    private let workspace: NSWorkspace
    private let ownBundleIdentifier: String?

    init(
        workspace: NSWorkspace = .shared,
        ownBundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) {
        self.workspace = workspace
        self.ownBundleIdentifier = ownBundleIdentifier
    }

    func snapshotWindows() throws -> [DiscoveredWindow] {
        guard AXIsProcessTrusted() else {
            AppLogger.platform.error("Window discovery skipped because Accessibility permission is not authorized")
            throw AXWindowDiscoveryError.accessibilityPermissionDenied
        }

        let apps = workspace.runningApplications.filter(shouldInspect)
        let windows = apps.flatMap(discoveredWindows(for:))

        AppLogger.platform.info(
            "Discovered \(windows.count, privacy: .public) candidate windows across \(apps.count, privacy: .public) applications"
        )

        return windows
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

    private func discoveredWindows(for app: NSRunningApplication) -> [DiscoveredWindow] {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard let windowElements = copyAttribute(appElement, attribute: kAXWindowsAttribute) as? [AXUIElement] else {
            return []
        }

        let appName = app.localizedName ?? app.bundleIdentifier ?? "Unknown App"

        return windowElements.enumerated().compactMap { index, windowElement in
            discoveredWindow(
                from: windowElement,
                index: index,
                appName: appName,
                bundleID: app.bundleIdentifier,
                pid: app.processIdentifier
            )
        }
    }

    private func discoveredWindow(
        from windowElement: AXUIElement,
        index: Int,
        appName: String,
        bundleID: String?,
        pid: pid_t
    ) -> DiscoveredWindow? {
        let role = copyAttribute(windowElement, attribute: kAXRoleAttribute) as? String
        guard role == kAXWindowRole as String else {
            return nil
        }

        let title = copyAttribute(windowElement, attribute: kAXTitleAttribute) as? String
        let isMinimized = (copyAttribute(windowElement, attribute: kAXMinimizedAttribute) as? Bool) ?? false
        let frame = frame(for: windowElement)
        let windowID = windowIdentifier(for: windowElement, pid: pid, index: index)

        if isLikelyNonSwitchable(frame: frame, isMinimized: isMinimized) {
            return nil
        }

        return DiscoveredWindow(
            axWindowID: windowID,
            pid: pid,
            windowIndex: index,
            appName: appName,
            bundleID: bundleID,
            title: normalizedTitle(title),
            frame: frame,
            isMinimized: isMinimized
        )
    }

    private func normalizedTitle(_ title: String?) -> String? {
        guard let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.isEmpty == false else {
            return nil
        }

        return trimmed
    }

    private func isLikelyNonSwitchable(frame: CGRect?, isMinimized: Bool) -> Bool {
        guard isMinimized == false, let frame else { return false }
        return frame.width <= 1 || frame.height <= 1
    }

    private func windowIdentifier(for windowElement: AXUIElement, pid: pid_t, index: Int) -> String {
        "\(pid)-\(Unmanaged.passUnretained(windowElement).toOpaque())-\(index)"
    }

    private func frame(for windowElement: AXUIElement) -> CGRect? {
        guard
            let positionValue = copyAXValue(windowElement, attribute: kAXPositionAttribute),
            let sizeValue = copyAXValue(windowElement, attribute: kAXSizeAttribute)
        else {
            return nil
        }

        var point = CGPoint.zero
        var size = CGSize.zero
        let pointSuccess = AXValueGetValue(positionValue, .cgPoint, &point)
        let sizeSuccess = AXValueGetValue(sizeValue, .cgSize, &size)

        guard pointSuccess, sizeSuccess else {
            return nil
        }

        return CGRect(origin: point, size: size)
    }

    private func copyAttribute(_ element: AXUIElement, attribute: String) -> AnyObject? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)

        guard result == .success else {
            return nil
        }

        return value
    }

    private func copyAXValue(_ element: AXUIElement, attribute: String) -> AXValue? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)

        guard
            result == .success,
            let value,
            CFGetTypeID(value) == AXValueGetTypeID()
        else {
            return nil
        }

        return unsafeDowncast(value, to: AXValue.self)
    }
}
