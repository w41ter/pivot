@preconcurrency import ApplicationServices
import AppKit
import CoreGraphics
import Foundation

protocol WindowActivating: AnyObject {
    func activate(window: WindowRecord) throws
}

enum AXWindowActivationError: Error {
    case accessibilityPermissionDenied
    case appUnavailable
    case windowUnavailable
    case cannotRestoreMinimizedWindow
    case cannotRaiseWindow
}

final class AXWindowActivationService: WindowActivating {
    func activate(window: WindowRecord) throws {
        guard AXIsProcessTrusted() else {
            throw AXWindowActivationError.accessibilityPermissionDenied
        }

        guard let application = NSRunningApplication(processIdentifier: window.pid), application.isTerminated == false else {
            throw AXWindowActivationError.appUnavailable
        }

        let appElement = AXUIElementCreateApplication(window.pid)
        guard let windowElement = findWindowElement(for: window, in: appElement) else {
            throw AXWindowActivationError.windowUnavailable
        }

        if window.isMinimized {
            try restoreWindowIfNeeded(windowElement)
        }

        application.activate(options: [.activateAllWindows])

        let raiseResult = AXUIElementPerformAction(windowElement, kAXRaiseAction as CFString)
        guard raiseResult == .success || raiseResult == .actionUnsupported else {
            throw AXWindowActivationError.cannotRaiseWindow
        }

        _ = AXUIElementSetAttributeValue(appElement, kAXMainAttribute as CFString, kCFBooleanTrue)
        _ = AXUIElementSetAttributeValue(appElement, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        _ = AXUIElementSetAttributeValue(windowElement, kAXMainAttribute as CFString, kCFBooleanTrue)
        _ = AXUIElementSetAttributeValue(windowElement, kAXFocusedAttribute as CFString, kCFBooleanTrue)

        AppLogger.platform.info(
            "Activated window \(window.appName, privacy: .public) / \(window.title, privacy: .public) on \(window.screenName, privacy: .public)"
        )
    }

    private func restoreWindowIfNeeded(_ windowElement: AXUIElement) throws {
        let restoreResult = AXUIElementSetAttributeValue(windowElement, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
        guard restoreResult == .success else {
            throw AXWindowActivationError.cannotRestoreMinimizedWindow
        }
    }

    private func findWindowElement(for window: WindowRecord, in appElement: AXUIElement) -> AXUIElement? {
        guard let windowElements = copyAttribute(appElement, attribute: kAXWindowsAttribute) as? [AXUIElement] else {
            return nil
        }

        if window.platformRef.windowIndex < windowElements.count {
            let indexedWindow = windowElements[window.platformRef.windowIndex]
            if matches(window, element: indexedWindow) {
                return indexedWindow
            }
        }

        return windowElements.first { matches(window, element: $0) }
    }

    private func matches(_ window: WindowRecord, element: AXUIElement) -> Bool {
        let title = (copyAttribute(element, attribute: kAXTitleAttribute) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedTitle = (title?.isEmpty == false) ? title : "(Untitled Window)"
        let isMinimized = (copyAttribute(element, attribute: kAXMinimizedAttribute) as? Bool) ?? false
        let frame = frame(for: element)

        guard normalizedTitle == window.title else { return false }
        guard isMinimized == window.isMinimized else { return false }

        if let expectedFrame = window.frame, let actualFrame = frame {
            return framesApproximatelyEqual(expectedFrame, actualFrame)
        }

        return true
    }

    private func framesApproximatelyEqual(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) < 2 &&
        abs(lhs.origin.y - rhs.origin.y) < 2 &&
        abs(lhs.size.width - rhs.size.width) < 2 &&
        abs(lhs.size.height - rhs.size.height) < 2
    }

    private func copyAttribute(_ element: AXUIElement, attribute: String) -> AnyObject? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)

        guard result == .success else {
            return nil
        }

        return value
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
