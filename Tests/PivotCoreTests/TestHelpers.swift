import CoreGraphics
import AppKit
import Foundation
@testable import PivotCore

func makeScreen(
    id: String,
    index: Int,
    name: String,
    frame: CGRect,
    visibleFrame: CGRect? = nil
) -> ScreenDescriptor {
    ScreenDescriptor(
        id: id,
        index: index,
        name: name,
        frame: frame,
        visibleFrame: visibleFrame
    )
}

final class TestHotkeyRegistrar: HotkeyRegistering {
    private let failingHotkeys: Set<GlobalHotkey>
    private let enforcesUniqueHotkeys: Bool
    private(set) var unregisterCalls: [UInt32] = []
    private var dispatcher: (@Sendable (UInt32) -> Void)?
    private var registeredHotkeysByIdentifier: [UInt32: GlobalHotkey] = [:]

    init(failingHotkeys: Set<GlobalHotkey> = [], enforcesUniqueHotkeys: Bool = false) {
        self.failingHotkeys = failingHotkeys
        self.enforcesUniqueHotkeys = enforcesUniqueHotkeys
    }

    func installEventHandler(_ dispatcher: @escaping @Sendable (UInt32) -> Void) -> Result<Void, HotkeyRegistryError> {
        self.dispatcher = dispatcher
        return .success(())
    }

    func uninstallEventHandler() {}

    func register(hotkey: GlobalHotkey, identifier: UInt32) -> Result<Void, HotkeyRegistryError> {
        if failingHotkeys.contains(hotkey) {
            return .failure(
                HotkeyRegistryError(reason: "The hotkey \(hotkey.displayName) could not be registered.")
            )
        }

        if enforcesUniqueHotkeys,
            registeredHotkeysByIdentifier.contains(where: { $0.key != identifier && $0.value == hotkey }) {
            return .failure(
                HotkeyRegistryError(reason: "The hotkey \(hotkey.displayName) is already registered.")
            )
        }

        registeredHotkeysByIdentifier[identifier] = hotkey

        return .success(())
    }

    func unregister(identifier: UInt32) {
        unregisterCalls.append(identifier)
        registeredHotkeysByIdentifier[identifier] = nil
    }

    func invoke(identifier: UInt32) {
        dispatcher?(identifier)
    }
}

@MainActor
final class TestJavaScriptRuntimeHost: JavaScriptRuntimeHosting {
    var isLoaded = false
    var onRuntimeError: (@MainActor @Sendable (RuntimeLoadError) -> Void)?
    var onLogMessage: (@MainActor @Sendable (String) -> Void)?
    var loadCalls: [(path: String, options: RuntimeHostLoadOptions)] = []
    var stopCallCount = 0
    var loadError: RuntimeLoadError?

    func loadScript(from path: String, options: RuntimeHostLoadOptions) throws {
        loadCalls.append((path, options))
        if let loadError {
            throw loadError
        }
        isLoaded = true
    }

    func reloadScript(from path: String, options: RuntimeHostLoadOptions) throws {
        try loadScript(from: path, options: options)
    }

    func stop() {
        stopCallCount += 1
        isLoaded = false
    }
}

final class TestWindowMutationService: WindowMutating, WindowModeling {
    enum Operation: Equatable {
        case focusedWindowObject
        case frontmostWindowObject
        case screenObjects
        case mainScreenObject
        case move(DisplayDirection)
        case moveToScreen(String)
        case moveToUnit(CGRect)
        case maximize
        case restore
        case toggleMaximize
        case setFrame(CGRect)
        case setFrameInScreenBounds(CGRect)
    }

    var operations: [Operation] = []
    var error: Error?
    var focusedTarget = WindowMutationTarget(
        identity: WindowLayoutIdentity(pid: 1, axWindowID: "focused"),
        frame: CGRect(x: 0, y: 0, width: 100, height: 100),
        screen: makeScreen(
            id: "screen",
            index: 1,
            name: "Screen",
            frame: CGRect(x: 0, y: 0, width: 1000, height: 800)
        ),
        capabilities: .movableAndResizable
    )
    var screens: [ScreenDescriptor] = [
        makeScreen(
            id: "screen",
            index: 1,
            name: "Screen",
            frame: CGRect(x: 0, y: 0, width: 1000, height: 800)
        )
    ]
    var neighbors: [String: [DisplayDirection: String]] = [:]

    func focusedWindow() throws -> WindowMutationTarget {
        if let error {
            throw error
        }
        return focusedTarget
    }

    func focusedWindowObject() throws -> (any WindowScripting)? {
        if let error {
            throw error
        }
        operations.append(.focusedWindowObject)
        return TestWindowObject(service: self, identity: focusedTarget.identity)
    }

    func frontmostWindowObject() throws -> (any WindowScripting)? {
        if let error {
            throw error
        }
        operations.append(.frontmostWindowObject)
        return TestWindowObject(service: self, identity: focusedTarget.identity)
    }

    func screenObjects() -> [any ScreenScripting] {
        operations.append(.screenObjects)
        return screens.map { TestScreenObject(descriptor: $0, service: self) }
    }

    func mainScreenObject() -> (any ScreenScripting)? {
        operations.append(.mainScreenObject)
        return screens.first.map { TestScreenObject(descriptor: $0, service: self) }
    }

    func moveFocusedWindow(in direction: DisplayDirection) throws {
        if let error {
            throw error
        }
        operations.append(.move(direction))
    }

    func maximizeFocusedWindow() throws {
        if let error {
            throw error
        }
        operations.append(.maximize)
    }

    func restoreFocusedWindow() throws {
        if let error {
            throw error
        }
        operations.append(.restore)
    }

    func toggleMaximizeFocusedWindow() throws {
        if let error {
            throw error
        }
        operations.append(.toggleMaximize)
    }

    fileprivate func frame(for identity: WindowLayoutIdentity) throws -> CGRect {
        if let error {
            throw error
        }
        guard focusedTarget.identity == identity else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        return focusedTarget.frame
    }

    fileprivate func screen(for identity: WindowLayoutIdentity) throws -> ScreenDescriptor {
        if let error {
            throw error
        }
        guard focusedTarget.identity == identity else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        return focusedTarget.screen
    }

    fileprivate func setFrame(_ frame: CGRect, for identity: WindowLayoutIdentity) throws {
        if let error {
            throw error
        }
        guard focusedTarget.identity == identity else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        operations.append(.setFrame(frame))
        focusedTarget = WindowMutationTarget(
            identity: identity,
            frame: frame,
            screen: focusedTarget.screen,
            capabilities: focusedTarget.capabilities
        )
    }

    fileprivate func setFrameInScreenBounds(_ frame: CGRect, for identity: WindowLayoutIdentity) throws {
        if let error {
            throw error
        }
        guard focusedTarget.identity == identity else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        operations.append(.setFrameInScreenBounds(frame))
        focusedTarget = WindowMutationTarget(
            identity: identity,
            frame: frame,
            screen: focusedTarget.screen,
            capabilities: focusedTarget.capabilities
        )
    }

    fileprivate func maximize(_ identity: WindowLayoutIdentity) throws {
        try maximizeFocusedWindow()
        focusedTarget = WindowMutationTarget(
            identity: identity,
            frame: focusedTarget.screen.visibleFrame,
            screen: focusedTarget.screen,
            capabilities: focusedTarget.capabilities
        )
    }

    fileprivate func restore(_ identity: WindowLayoutIdentity) throws {
        try restoreFocusedWindow()
    }

    fileprivate func toggleMaximize(_ identity: WindowLayoutIdentity) throws {
        try toggleMaximizeFocusedWindow()
    }

    fileprivate func moveToScreen(_ screen: ScreenDescriptor, identity: WindowLayoutIdentity) throws {
        if let error {
            throw error
        }
        guard focusedTarget.identity == identity else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        operations.append(.moveToScreen(screen.id))
        focusedTarget = WindowMutationTarget(
            identity: identity,
            frame: focusedTarget.frame,
            screen: screen,
            capabilities: focusedTarget.capabilities
        )
    }

    fileprivate func moveOneScreen(_ direction: DisplayDirection, identity: WindowLayoutIdentity) throws {
        try moveFocusedWindow(in: direction)
        if let nextScreenID = neighbors[focusedTarget.screen.id]?[direction],
            let screen = screens.first(where: { $0.id == nextScreenID }) {
            focusedTarget = WindowMutationTarget(
                identity: identity,
                frame: focusedTarget.frame,
                screen: screen,
                capabilities: focusedTarget.capabilities
            )
        }
    }

    fileprivate func moveToUnit(_ rect: CGRect, identity: WindowLayoutIdentity) throws {
        if let error {
            throw error
        }
        guard focusedTarget.identity == identity else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        operations.append(.moveToUnit(rect))
    }

    fileprivate func neighboringScreen(from screenID: String, direction: DisplayDirection) -> ScreenDescriptor? {
        guard let nextScreenID = neighbors[screenID]?[direction] else {
            return nil
        }
        return screens.first(where: { $0.id == nextScreenID })
    }
}

private final class TestWindowObject: WindowScripting {
    let id: String
    private let identity: WindowLayoutIdentity
    private unowned let service: TestWindowMutationService

    init(service: TestWindowMutationService, identity: WindowLayoutIdentity) {
        self.id = identity.axWindowID
        self.identity = identity
        self.service = service
    }

    func frame() throws -> CGRect {
        try service.frame(for: identity)
    }

    func screen() throws -> any ScreenScripting {
        try TestScreenObject(descriptor: service.screen(for: identity), service: service)
    }

    func setFrame(_ frame: CGRect) throws {
        try service.setFrame(frame, for: identity)
    }

    func setFrameInScreenBounds(_ frame: CGRect) throws {
        try service.setFrameInScreenBounds(frame, for: identity)
    }

    func maximize() throws {
        try service.maximize(identity)
    }

    func restore() throws {
        try service.restore(identity)
    }

    func toggleMaximize() throws {
        try service.toggleMaximize(identity)
    }

    func moveToScreen(_ screen: any ScreenScripting) throws {
        guard let screen = screen as? TestScreenObject else {
            throw AXWindowMutationError.focusedWindowUnavailable
        }
        try service.moveToScreen(screen.descriptor, identity: identity)
    }

    func moveOneScreen(in direction: DisplayDirection) throws {
        try service.moveOneScreen(direction, identity: identity)
    }

    func moveToUnit(_ unitRect: CGRect, on screen: (any ScreenScripting)?) throws {
        try service.moveToUnit(unitRect, identity: identity)
    }
}

private final class TestScreenObject: ScreenScripting {
    let id: String
    let name: String
    fileprivate let descriptor: ScreenDescriptor
    private unowned let service: TestWindowMutationService

    init(descriptor: ScreenDescriptor, service: TestWindowMutationService) {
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
        service.neighboringScreen(from: descriptor.id, direction: direction)
            .map { TestScreenObject(descriptor: $0, service: service) }
    }
}

func makeWindow(
    id: String,
    appName: String,
    title: String,
    isMinimized: Bool = false,
    screenName: String = "Built-in",
    screenIndex: Int = 1,
    workingDirectory: String? = nil
) -> WindowRecord {
    WindowRecord(
        id: WindowID(rawValue: id),
        platformRef: WindowPlatformReference(axWindowID: id, pid: 42, windowIndex: 0),
        pid: 42,
        appName: appName,
        bundleID: nil,
        title: title,
        isMinimized: isMinimized,
        frame: CGRect(x: 40, y: 40, width: 800, height: 600),
        screen: ScreenDescriptor(
            id: "screen-\(screenIndex)",
            index: screenIndex,
            name: screenName,
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        ),
        workingDir: workingDirectory
    )
}

func makeApp(
    pid: pid_t = 42,
    appName: String,
    bundleID: String? = nil,
    activationPolicy: NSApplication.ActivationPolicy = .regular,
    isActive: Bool = false
) -> AppRecord {
    AppRecord(
        pid: pid,
        appName: appName,
        bundleID: bundleID,
        activationPolicy: activationPolicy,
        isActive: isActive
    )
}
