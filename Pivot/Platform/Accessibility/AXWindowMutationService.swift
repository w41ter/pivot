@preconcurrency import ApplicationServices
import AppKit
import CoreGraphics
import Foundation

protocol WindowMutating: AnyObject {
    func focusedWindow() throws -> WindowMutationTarget
    func moveFocusedWindow(in direction: DisplayDirection) throws
    func maximizeFocusedWindow() throws
    func restoreFocusedWindow() throws
    func toggleMaximizeFocusedWindow() throws
}

enum AXWindowMutationError: Error, Equatable {
    case accessibilityPermissionDenied
    case focusedApplicationUnavailable
    case focusedWindowUnavailable
    case focusedWindowMissingFrame
    case focusedWindowNotOnKnownScreen
    case noScreenInDirection(DisplayDirection)
    case unsupportedOperation(reason: String)
    case noStoredRestoreFrame
}

struct WindowMutationTarget: Equatable {
    let identity: WindowLayoutIdentity
    let frame: CGRect
    let screen: ScreenDescriptor
}

protocol AXWindowMutationBackend: AnyObject {
    func focusedWindow() throws -> AXWindowMutationSnapshot
    func setFrame(_ frame: CGRect, for identity: WindowLayoutIdentity) throws
}

struct AXWindowMutationSnapshot: Equatable {
    let identity: WindowLayoutIdentity
    let frame: CGRect?
}

final class AXWindowMutationService: WindowMutating {
    private let backend: AXWindowMutationBackend
    private let screenProvider: ScreenProviding
    private let displayGraphResolver: DisplayGraphResolving
    private let layoutStore: WindowLayoutStoring

    init(
        backend: AXWindowMutationBackend = SystemAXWindowMutationBackend(),
        screenProvider: ScreenProviding = ScreenService(),
        displayGraphResolver: DisplayGraphResolving = DisplayGraphResolver(),
        layoutStore: WindowLayoutStoring = WindowLayoutStore()
    ) {
        self.backend = backend
        self.screenProvider = screenProvider
        self.displayGraphResolver = displayGraphResolver
        self.layoutStore = layoutStore
    }

    func focusedWindow() throws -> WindowMutationTarget {
        let snapshot = try backend.focusedWindow()
        guard let frame = snapshot.frame else {
            throw AXWindowMutationError.focusedWindowMissingFrame
        }
        guard let screen = screenProvider.screen(for: frame) else {
            throw AXWindowMutationError.focusedWindowNotOnKnownScreen
        }

        return WindowMutationTarget(identity: snapshot.identity, frame: frame, screen: screen)
    }

    func moveFocusedWindow(in direction: DisplayDirection) throws {
        let target = try focusedWindow()
        let screens = screenProvider.allScreens()
        guard let destinationScreen = displayGraphResolver.neighboringScreen(
            from: target.screen,
            direction: direction,
            screens: screens
        ) else {
            throw AXWindowMutationError.noScreenInDirection(direction)
        }

        let movedFrame = translatedFrame(
            target.frame,
            from: target.screen.visibleFrame,
            to: destinationScreen.visibleFrame
        )
        try backend.setFrame(movedFrame, for: target.identity)
    }

    func maximizeFocusedWindow() throws {
        let target = try focusedWindow()
        let shouldRecordRestoreFrame = layoutStore.restoreFrame(for: target.identity) == nil
        if shouldRecordRestoreFrame {
            layoutStore.recordRestoreFrame(target.frame, for: target.identity)
        }
        do {
            try backend.setFrame(target.screen.visibleFrame, for: target.identity)
        } catch {
            if shouldRecordRestoreFrame {
                layoutStore.clearRestoreFrame(for: target.identity)
            }
            throw error
        }
    }

    func restoreFocusedWindow() throws {
        let target = try focusedWindow()
        guard let restoreFrame = layoutStore.takeRestoreFrame(for: target.identity) else {
            throw AXWindowMutationError.noStoredRestoreFrame
        }
        do {
            try backend.setFrame(restoreFrame, for: target.identity)
        } catch {
            layoutStore.recordRestoreFrame(restoreFrame, for: target.identity)
            throw error
        }
    }

    func toggleMaximizeFocusedWindow() throws {
        let target = try focusedWindow()
        if let restoreFrame = layoutStore.takeRestoreFrame(for: target.identity) {
            do {
                try backend.setFrame(restoreFrame, for: target.identity)
            } catch {
                layoutStore.recordRestoreFrame(restoreFrame, for: target.identity)
                throw error
            }
            return
        }

        layoutStore.recordRestoreFrame(target.frame, for: target.identity)
        do {
            try backend.setFrame(target.screen.visibleFrame, for: target.identity)
        } catch {
            layoutStore.clearRestoreFrame(for: target.identity)
            throw error
        }
    }

    private func translatedFrame(_ frame: CGRect, from sourceArea: CGRect, to destinationArea: CGRect) -> CGRect {
        let width = min(frame.width, destinationArea.width)
        let height = min(frame.height, destinationArea.height)
        let xRatio = normalizedOffset(frame.minX, span: frame.width, within: sourceArea.minX, extent: sourceArea.width)
        let yRatio = normalizedOffset(frame.minY, span: frame.height, within: sourceArea.minY, extent: sourceArea.height)

        let unclampedOrigin = CGPoint(
            x: destinationArea.minX + xRatio * max(destinationArea.width - width, 0),
            y: destinationArea.minY + yRatio * max(destinationArea.height - height, 0)
        )

        return clamp(
            CGRect(origin: unclampedOrigin, size: CGSize(width: width, height: height)),
            to: destinationArea
        )
    }

    private func normalizedOffset(_ origin: CGFloat, span: CGFloat, within containerOrigin: CGFloat, extent: CGFloat) -> CGFloat {
        let available = max(extent - span, 0)
        guard available > 0 else { return 0 }
        return min(max((origin - containerOrigin) / available, 0), 1)
    }

    private func clamp(_ frame: CGRect, to bounds: CGRect) -> CGRect {
        let width = min(frame.width, bounds.width)
        let height = min(frame.height, bounds.height)
        let x = min(max(frame.minX, bounds.minX), bounds.maxX - width)
        let y = min(max(frame.minY, bounds.minY), bounds.maxY - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }
}

final class SystemAXWindowMutationBackend: AXWindowMutationBackend {
    func focusedWindow() throws -> AXWindowMutationSnapshot {
        guard AXIsProcessTrusted() else {
            throw AXWindowMutationError.accessibilityPermissionDenied
        }

        guard let application = NSWorkspace.shared.frontmostApplication, application.isTerminated == false else {
            throw AXWindowMutationError.focusedApplicationUnavailable
        }

        let appElement = AXUIElementCreateApplication(application.processIdentifier)
        guard let value = copyAttribute(appElement, attribute: kAXFocusedWindowAttribute) else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        let windowElement = unsafeDowncast(value, to: AXUIElement.self)

        let identity = WindowLayoutIdentity(
            pid: application.processIdentifier,
            axWindowID: "\(application.processIdentifier)-\(Unmanaged.passUnretained(windowElement).toOpaque())"
        )

        return AXWindowMutationSnapshot(
            identity: identity,
            frame: frame(for: windowElement)
        )
    }

    func setFrame(_ frame: CGRect, for identity: WindowLayoutIdentity) throws {
        guard AXIsProcessTrusted() else {
            throw AXWindowMutationError.accessibilityPermissionDenied
        }

        let appElement = AXUIElementCreateApplication(identity.pid)
        guard let windowElement = findWindowElement(identity: identity, in: appElement) else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }

        var position = CGPoint(x: frame.minX, y: frame.minY)
        var size = CGSize(width: frame.width, height: frame.height)
        guard
            let positionValue = AXValueCreate(.cgPoint, &position),
            let sizeValue = AXValueCreate(.cgSize, &size)
        else {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window frame could not be converted into Accessibility values."
            )
        }

        let positionResult = AXUIElementSetAttributeValue(windowElement, kAXPositionAttribute as CFString, positionValue)
        let sizeResult = AXUIElementSetAttributeValue(windowElement, kAXSizeAttribute as CFString, sizeValue)

        guard positionResult == .success, sizeResult == .success else {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window does not support move or resize via Accessibility."
            )
        }
    }

    private func findWindowElement(identity: WindowLayoutIdentity, in appElement: AXUIElement) -> AXUIElement? {
        guard let windows = copyAttribute(appElement, attribute: kAXWindowsAttribute) as? [AXUIElement] else {
            return nil
        }

        return windows.first {
            let derivedIdentity = "\(identity.pid)-\(Unmanaged.passUnretained($0).toOpaque())"
            return derivedIdentity == identity.axWindowID
        }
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
        guard result == .success else { return nil }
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
