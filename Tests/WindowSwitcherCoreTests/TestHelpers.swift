import CoreGraphics
import Foundation
@testable import WindowSwitcherCore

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

final class TestWindowMutationService: WindowMutating {
    enum Operation: Equatable {
        case move(DisplayDirection)
        case maximize
        case restore
        case toggleMaximize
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
        )
    )

    func focusedWindow() throws -> WindowMutationTarget {
        if let error {
            throw error
        }
        return focusedTarget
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
