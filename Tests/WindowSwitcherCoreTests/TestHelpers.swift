import CoreGraphics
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
    private(set) var unregisterCalls: [UInt32] = []

    init(failingHotkeys: Set<GlobalHotkey> = []) {
        self.failingHotkeys = failingHotkeys
    }

    func installEventHandler(_ dispatcher: @escaping @Sendable (UInt32) -> Void) -> Result<Void, HotkeyRegistryError> {
        .success(())
    }

    func uninstallEventHandler() {}

    func register(hotkey: GlobalHotkey, identifier: UInt32) -> Result<Void, HotkeyRegistryError> {
        if failingHotkeys.contains(hotkey) {
            return .failure(
                HotkeyRegistryError(reason: "The hotkey \(hotkey.displayName) could not be registered.")
            )
        }

        return .success(())
    }

    func unregister(identifier: UInt32) {
        unregisterCalls.append(identifier)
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
