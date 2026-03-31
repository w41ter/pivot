@preconcurrency import ApplicationServices
import AppKit
import CoreGraphics
import Foundation

protocol WindowModeling: AnyObject {
    func focusedWindowObject() throws -> (any WindowScripting)?
    func frontmostWindowObject() throws -> (any WindowScripting)?
    func screenObjects() -> [any ScreenScripting]
    func mainScreenObject() -> (any ScreenScripting)?
}

protocol WindowMutating: AnyObject {
    func focusedWindow() throws -> WindowMutationTarget
    func moveFocusedWindow(in direction: DisplayDirection) throws
    func maximizeFocusedWindow() throws
    func restoreFocusedWindow() throws
    func toggleMaximizeFocusedWindow() throws
}

protocol WindowScripting: AnyObject {
    var id: String { get }

    func frame() throws -> CGRect
    func screen() throws -> any ScreenScripting
    func setFrame(_ frame: CGRect) throws
    func setFrameInScreenBounds(_ frame: CGRect) throws
    func maximize() throws
    func restore() throws
    func toggleMaximize() throws
    func moveToScreen(_ screen: any ScreenScripting) throws
    func moveOneScreen(in direction: DisplayDirection) throws
    func moveToUnit(_ unitRect: CGRect, on screen: (any ScreenScripting)?) throws
}

protocol ScreenScripting: AnyObject {
    var id: String { get }
    var name: String { get }

    func frame() -> CGRect
    func fullFrame() -> CGRect
    func toUnitRect(_ rect: CGRect) -> CGRect
    func fromUnitRect(_ unitRect: CGRect) -> CGRect
    func neighboringScreen(in direction: DisplayDirection, from frame: CGRect?, strict: Bool) -> (any ScreenScripting)?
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
    let capabilities: AXWindowMutationCapabilities
}

protocol AXWindowMutationBackend: AnyObject {
    func focusedWindow() throws -> AXWindowMutationSnapshot
    func snapshot(for identity: WindowLayoutIdentity) throws -> AXWindowMutationSnapshot?
    func setPosition(_ position: CGPoint, for identity: WindowLayoutIdentity) throws
    func setSize(_ size: CGSize, for identity: WindowLayoutIdentity) throws
}

struct AXWindowMutationCapabilities: Equatable {
    let canMove: Bool
    let canResize: Bool

    static let movableAndResizable = AXWindowMutationCapabilities(canMove: true, canResize: true)
}

struct AXWindowMutationSnapshot: Equatable {
    let identity: WindowLayoutIdentity
    let frame: CGRect?
    let capabilities: AXWindowMutationCapabilities

    init(
        identity: WindowLayoutIdentity,
        frame: CGRect?,
        capabilities: AXWindowMutationCapabilities = .movableAndResizable
    ) {
        self.identity = identity
        self.frame = frame
        self.capabilities = capabilities
    }
}

final class AXWindowMutationService: WindowMutating, WindowModeling {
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
        return try target(for: snapshot)
    }

    func focusedWindowObject() throws -> (any WindowScripting)? {
        let target = try focusedWindow()
        return AXWindowObject(identity: target.identity, service: self)
    }

    func frontmostWindowObject() throws -> (any WindowScripting)? {
        try focusedWindowObject()
    }

    func screenObjects() -> [any ScreenScripting] {
        screenProvider.allScreens().map { AXScreenObject(descriptor: $0, service: self) }
    }

    func mainScreenObject() -> (any ScreenScripting)? {
        screenProvider.currentActiveScreen().map { AXScreenObject(descriptor: $0, service: self) }
    }

    func moveFocusedWindow(in direction: DisplayDirection) throws {
        let target = try focusedWindow()
        guard let destinationScreen = neighboringScreen(
            from: target.screen,
            direction: direction,
            strict: false
        ) else {
            throw AXWindowMutationError.noScreenInDirection(direction)
        }

        let movedFrame = translatedFrame(
            target.frame,
            from: target.screen.visibleFrame,
            to: destinationScreen.visibleFrame,
            preserveSize: target.capabilities.canResize == false
        )
        try setFrame(clampForScreenMove(movedFrame, to: destinationScreen.visibleFrame, preserveSize: target.capabilities.canResize == false), for: target)
    }

    func maximizeFocusedWindow() throws {
        guard let window = try focusedWindowObject() else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        try window.maximize()
    }

    func restoreFocusedWindow() throws {
        guard let window = try focusedWindowObject() else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        try window.restore()
    }

    func toggleMaximizeFocusedWindow() throws {
        guard let window = try focusedWindowObject() else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        try window.toggleMaximize()
    }

    fileprivate func target(for identity: WindowLayoutIdentity) throws -> WindowMutationTarget {
        guard let snapshot = try backend.snapshot(for: identity) else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }

        return try target(for: snapshot)
    }

    fileprivate func setFrame(_ frame: CGRect, for identity: WindowLayoutIdentity) throws {
        let target = try target(for: identity)
        try setFrame(frame, for: target)
    }

    fileprivate func setFrame(_ frame: CGRect, for target: WindowMutationTarget) throws {
        let accessibilityFrame = screenProvider.accessibilityFrame(for: frame) ?? frame
        try apply(accessibilityFrame, to: target)
    }

    fileprivate func moveWindow(
        with identity: WindowLayoutIdentity,
        to destinationScreen: any ScreenScripting
    ) throws {
        let target = try target(for: identity)
        let preserveSize = target.capabilities.canResize == false
        let destinationFrame = clampForScreenMove(
            translatedFrame(
                target.frame,
                from: target.screen.visibleFrame,
                to: destinationScreen.frame(),
                preserveSize: preserveSize
            ),
            to: destinationScreen.frame(),
            preserveSize: preserveSize
        )

        try setFrame(destinationFrame, for: target)
    }

    fileprivate func moveWindow(
        with identity: WindowLayoutIdentity,
        in direction: DisplayDirection
    ) throws {
        let target = try target(for: identity)
        guard let destinationScreen = neighboringScreen(
            from: target.screen,
            direction: direction,
            strict: false
        ) else {
            throw AXWindowMutationError.noScreenInDirection(direction)
        }

        try moveWindow(
            with: identity,
            to: AXScreenObject(descriptor: destinationScreen, service: self)
        )
    }

    fileprivate func moveWindowToUnit(
        with identity: WindowLayoutIdentity,
        unitRect: CGRect,
        on screen: (any ScreenScripting)?
    ) throws {
        let target = try target(for: identity)
        let destinationScreen = screen ?? AXScreenObject(descriptor: target.screen, service: self)
        try setFrame(destinationScreen.fromUnitRect(unitRect), for: target)
    }

    fileprivate func maximizeWindow(with identity: WindowLayoutIdentity) throws {
        let target = try target(for: identity)
        let shouldRecordRestoreFrame = layoutStore.restoreFrame(for: target.identity) == nil
        if shouldRecordRestoreFrame {
            layoutStore.recordRestoreFrame(target.frame, for: target.identity)
        }
        do {
            try setFrame(target.screen.visibleFrame, for: target.identity)
        } catch {
            if shouldRecordRestoreFrame {
                layoutStore.clearRestoreFrame(for: target.identity)
            }
            throw error
        }
    }

    fileprivate func restoreWindow(with identity: WindowLayoutIdentity) throws {
        _ = try target(for: identity)
        guard let restoreFrame = layoutStore.takeRestoreFrame(for: identity) else {
            throw AXWindowMutationError.noStoredRestoreFrame
        }
        do {
            try setFrame(restoreFrame, for: identity)
        } catch {
            layoutStore.recordRestoreFrame(restoreFrame, for: identity)
            throw error
        }
    }

    fileprivate func toggleMaximizeWindow(with identity: WindowLayoutIdentity) throws {
        let target = try target(for: identity)
        if let restoreFrame = layoutStore.takeRestoreFrame(for: target.identity) {
            do {
                try setFrame(restoreFrame, for: target.identity)
            } catch {
                layoutStore.recordRestoreFrame(restoreFrame, for: target.identity)
                throw error
            }
            return
        }

        layoutStore.recordRestoreFrame(target.frame, for: target.identity)
        do {
            try setFrame(target.screen.visibleFrame, for: target.identity)
        } catch {
            layoutStore.clearRestoreFrame(for: target.identity)
            throw error
        }
    }

    fileprivate func clampFrameToVisibleBounds(_ frame: CGRect, preferredIdentity: WindowLayoutIdentity? = nil) throws -> CGRect {
        if let screen = screenProvider.screen(for: frame) {
            return clamp(frame, to: screen.visibleFrame)
        }
        if let preferredIdentity {
            let target = try target(for: preferredIdentity)
            return clamp(frame, to: target.screen.visibleFrame)
        }
        throw AXWindowMutationError.focusedWindowNotOnKnownScreen
    }

    fileprivate func neighboringScreen(
        from source: ScreenDescriptor,
        direction: DisplayDirection,
        strict: Bool
    ) -> ScreenDescriptor? {
        let screens = strict ? filteredScreens(from: source, direction: direction) : screenProvider.allScreens()
        return displayGraphResolver.neighboringScreen(from: source, direction: direction, screens: screens)
    }

    fileprivate func matchedScreen(for frame: CGRect?) -> ScreenDescriptor? {
        screenProvider.screen(for: frame)
    }

    private func target(for snapshot: AXWindowMutationSnapshot) throws -> WindowMutationTarget {
        guard let rawFrame = snapshot.frame else {
            throw AXWindowMutationError.focusedWindowMissingFrame
        }
        let frame = screenProvider.canonicalFrame(for: rawFrame) ?? rawFrame
        guard let screen = screenProvider.screen(for: frame) else {
            throw AXWindowMutationError.focusedWindowNotOnKnownScreen
        }

        return WindowMutationTarget(
            identity: snapshot.identity,
            frame: frame,
            screen: screen,
            capabilities: snapshot.capabilities
        )
    }

    private func filteredScreens(from source: ScreenDescriptor, direction: DisplayDirection) -> [ScreenDescriptor] {
        screenProvider.allScreens().filter { screen in
            if screen.id == source.id {
                return true
            }

            switch direction {
            case .left, .right:
                return overlapLength(source.frame.minY...source.frame.maxY, screen.frame.minY...screen.frame.maxY) > 0
            case .up, .down:
                return overlapLength(source.frame.minX...source.frame.maxX, screen.frame.minX...screen.frame.maxX) > 0
            }
        }
    }

    private func translatedFrame(
        _ frame: CGRect,
        from sourceArea: CGRect,
        to destinationArea: CGRect,
        preserveSize: Bool
    ) -> CGRect {
        let width = preserveSize ? frame.width : min(frame.width, destinationArea.width)
        let height = preserveSize ? frame.height : min(frame.height, destinationArea.height)
        let xRatio = normalizedOffset(frame.minX, span: frame.width, within: sourceArea.minX, extent: sourceArea.width)
        let yRatio = normalizedOffset(frame.minY, span: frame.height, within: sourceArea.minY, extent: sourceArea.height)

        let unclampedOrigin = CGPoint(
            x: destinationArea.minX + xRatio * max(destinationArea.width - width, 0),
            y: destinationArea.minY + yRatio * max(destinationArea.height - height, 0)
        )

        return CGRect(origin: unclampedOrigin, size: CGSize(width: width, height: height))
    }

    private func clampForScreenMove(_ frame: CGRect, to bounds: CGRect, preserveSize: Bool) -> CGRect {
        if preserveSize {
            return clampOriginPreservingSize(frame, to: bounds)
        }

        return clamp(frame, to: bounds)
    }

    private func toUnitRect(_ frame: CGRect, in bounds: CGRect) -> CGRect {
        CGRect(
            x: (frame.minX - bounds.minX) / bounds.width,
            y: (frame.minY - bounds.minY) / bounds.height,
            width: frame.width / bounds.width,
            height: frame.height / bounds.height
        )
    }

    private func fromUnitRect(_ unitRect: CGRect, in bounds: CGRect) -> CGRect {
        CGRect(
            x: bounds.minX + unitRect.minX * bounds.width,
            y: bounds.minY + unitRect.minY * bounds.height,
            width: unitRect.width * bounds.width,
            height: unitRect.height * bounds.height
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

    private func clampOriginPreservingSize(_ frame: CGRect, to bounds: CGRect) -> CGRect {
        let x: CGFloat
        if frame.width >= bounds.width {
            x = bounds.minX
        } else {
            x = min(max(frame.minX, bounds.minX), bounds.maxX - frame.width)
        }

        let y: CGFloat
        if frame.height >= bounds.height {
            y = bounds.minY
        } else {
            y = min(max(frame.minY, bounds.minY), bounds.maxY - frame.height)
        }

        return CGRect(x: x, y: y, width: frame.width, height: frame.height)
    }

    private func apply(_ frame: CGRect, to target: WindowMutationTarget) throws {
        let needsMove = differs(target.frame.minX, frame.minX) || differs(target.frame.minY, frame.minY)
        let needsResize = differs(target.frame.width, frame.width) || differs(target.frame.height, frame.height)

        if needsMove && target.capabilities.canMove == false {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window does not support moving via Accessibility."
            )
        }

        if needsResize && target.capabilities.canResize == false {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window does not support resizing via Accessibility."
            )
        }

        if needsMove {
            try backend.setPosition(CGPoint(x: frame.minX, y: frame.minY), for: target.identity)
        }

        if needsResize {
            try backend.setSize(CGSize(width: frame.width, height: frame.height), for: target.identity)
        }
    }

    private func differs(_ lhs: CGFloat, _ rhs: CGFloat) -> Bool {
        abs(lhs - rhs) > 0.001
    }

    private func overlapLength(_ lhs: ClosedRange<CGFloat>, _ rhs: ClosedRange<CGFloat>) -> CGFloat {
        max(0, min(lhs.upperBound, rhs.upperBound) - max(lhs.lowerBound, rhs.lowerBound))
    }
}

private final class AXWindowObject: WindowScripting {
    let id: String
    private let identity: WindowLayoutIdentity
    private unowned let service: AXWindowMutationService

    init(identity: WindowLayoutIdentity, service: AXWindowMutationService) {
        self.id = identity.axWindowID
        self.identity = identity
        self.service = service
    }

    func frame() throws -> CGRect {
        try service.target(for: identity).frame
    }

    func screen() throws -> any ScreenScripting {
        let target = try service.target(for: identity)
        return AXScreenObject(descriptor: target.screen, service: service)
    }

    func setFrame(_ frame: CGRect) throws {
        try service.setFrame(frame, for: identity)
    }

    func setFrameInScreenBounds(_ frame: CGRect) throws {
        let clampedFrame = try service.clampFrameToVisibleBounds(frame, preferredIdentity: identity)
        try service.setFrame(clampedFrame, for: identity)
    }

    func maximize() throws {
        try service.maximizeWindow(with: identity)
    }

    func restore() throws {
        try service.restoreWindow(with: identity)
    }

    func toggleMaximize() throws {
        try service.toggleMaximizeWindow(with: identity)
    }

    func moveToScreen(_ screen: any ScreenScripting) throws {
        try service.moveWindow(with: identity, to: screen)
    }

    func moveOneScreen(in direction: DisplayDirection) throws {
        try service.moveWindow(with: identity, in: direction)
    }

    func moveToUnit(_ unitRect: CGRect, on screen: (any ScreenScripting)?) throws {
        try service.moveWindowToUnit(with: identity, unitRect: unitRect, on: screen)
    }
}

private final class AXScreenObject: ScreenScripting {
    let id: String
    let name: String
    private let descriptor: ScreenDescriptor
    private unowned let service: AXWindowMutationService

    init(descriptor: ScreenDescriptor, service: AXWindowMutationService) {
        self.id = descriptor.id
        self.name = descriptor.name
        self.descriptor = descriptor
        self.service = service
    }

    func frame() -> CGRect {
        descriptor.visibleFrame
    }

    func fullFrame() -> CGRect {
        descriptor.frame
    }

    func toUnitRect(_ rect: CGRect) -> CGRect {
        CGRect(
            x: (rect.minX - descriptor.visibleFrame.minX) / descriptor.visibleFrame.width,
            y: (rect.minY - descriptor.visibleFrame.minY) / descriptor.visibleFrame.height,
            width: rect.width / descriptor.visibleFrame.width,
            height: rect.height / descriptor.visibleFrame.height
        )
    }

    func fromUnitRect(_ unitRect: CGRect) -> CGRect {
        CGRect(
            x: descriptor.visibleFrame.minX + unitRect.minX * descriptor.visibleFrame.width,
            y: descriptor.visibleFrame.minY + unitRect.minY * descriptor.visibleFrame.height,
            width: unitRect.width * descriptor.visibleFrame.width,
            height: unitRect.height * descriptor.visibleFrame.height
        )
    }

    func neighboringScreen(in direction: DisplayDirection, from frame: CGRect?, strict: Bool) -> (any ScreenScripting)? {
        let sourceDescriptor: ScreenDescriptor
        if let frame, let matchedScreen = service.matchedScreen(for: frame) {
            sourceDescriptor = matchedScreen
        } else {
            sourceDescriptor = descriptor
        }

        guard let neighbor = service.neighboringScreen(from: sourceDescriptor, direction: direction, strict: strict) else {
            return nil
        }

        return AXScreenObject(descriptor: neighbor, service: service)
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
            frame: frame(for: windowElement),
            capabilities: capabilities(for: windowElement)
        )
    }

    func snapshot(for identity: WindowLayoutIdentity) throws -> AXWindowMutationSnapshot? {
        guard AXIsProcessTrusted() else {
            throw AXWindowMutationError.accessibilityPermissionDenied
        }

        let appElement = AXUIElementCreateApplication(identity.pid)
        guard let windowElement = findWindowElement(identity: identity, in: appElement) else {
            return nil
        }

        return AXWindowMutationSnapshot(
            identity: identity,
            frame: frame(for: windowElement),
            capabilities: capabilities(for: windowElement)
        )
    }

    func setPosition(_ position: CGPoint, for identity: WindowLayoutIdentity) throws {
        guard AXIsProcessTrusted() else {
            throw AXWindowMutationError.accessibilityPermissionDenied
        }

        let appElement = AXUIElementCreateApplication(identity.pid)
        guard let windowElement = findWindowElement(identity: identity, in: appElement) else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }

        var position = position
        guard let positionValue = AXValueCreate(.cgPoint, &position) else {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window position could not be converted into an Accessibility value."
            )
        }

        let result = AXUIElementSetAttributeValue(windowElement, kAXPositionAttribute as CFString, positionValue)
        guard result == .success else {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window does not support moving via Accessibility."
            )
        }
    }

    func setSize(_ size: CGSize, for identity: WindowLayoutIdentity) throws {
        guard AXIsProcessTrusted() else {
            throw AXWindowMutationError.accessibilityPermissionDenied
        }

        let appElement = AXUIElementCreateApplication(identity.pid)
        guard let windowElement = findWindowElement(identity: identity, in: appElement) else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }

        var size = size
        guard let sizeValue = AXValueCreate(.cgSize, &size) else {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window size could not be converted into an Accessibility value."
            )
        }

        let result = AXUIElementSetAttributeValue(windowElement, kAXSizeAttribute as CFString, sizeValue)
        guard result == .success else {
            throw AXWindowMutationError.unsupportedOperation(
                reason: "The focused window does not support resizing via Accessibility."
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

    private func capabilities(for windowElement: AXUIElement) -> AXWindowMutationCapabilities {
        AXWindowMutationCapabilities(
            canMove: isAttributeSettable(windowElement, attribute: kAXPositionAttribute),
            canResize: isAttributeSettable(windowElement, attribute: kAXSizeAttribute)
        )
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

    private func isAttributeSettable(_ element: AXUIElement, attribute: String) -> Bool {
        var settable: DarwinBoolean = false
        let result = AXUIElementIsAttributeSettable(element, attribute as CFString, &settable)
        return result == .success && settable.boolValue
    }
}
