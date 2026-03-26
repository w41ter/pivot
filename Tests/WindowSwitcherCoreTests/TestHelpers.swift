import CoreGraphics
@testable import WindowSwitcherCore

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
