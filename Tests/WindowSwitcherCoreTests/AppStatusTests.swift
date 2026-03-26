import XCTest
@testable import WindowSwitcherCore

final class AppStatusTests: XCTestCase {
    @MainActor
    func testReadyRequiresAuthorizedAccessibilityAndRegisteredHotkey() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .authorized,
            hotkeyRegistrationStatus: .registered
        )

        XCTAssertEqual(coordinator.appStatus, .ready)
    }

    @MainActor
    func testAccessibilityMissingTakesPriorityOverHotkeyAvailability() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .denied,
            hotkeyRegistrationStatus: .unavailable(message: "busy")
        )

        XCTAssertEqual(coordinator.appStatus, .accessibilityPermissionMissing)
    }

    @MainActor
    func testHotkeyUnavailableIsReflectedWhenPermissionIsAuthorized() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .authorized,
            hotkeyRegistrationStatus: .unavailable(message: "conflict")
        )

        XCTAssertEqual(coordinator.appStatus, .hotkeyUnavailable)
    }

    func testLaunchConfigurationEnablesDebugWindowFromArgumentOrEnvironment() {
        XCTAssertTrue(
            AppLaunchConfiguration(arguments: ["WindowSwitcher", "--debug-window"], environment: [:]).showsDebugWindow
        )
        XCTAssertTrue(
            AppLaunchConfiguration(arguments: ["WindowSwitcher"], environment: ["WINDOW_SWITCHER_DEBUG_WINDOW": "true"]).showsDebugWindow
        )
        XCTAssertFalse(
            AppLaunchConfiguration(arguments: ["WindowSwitcher"], environment: [:]).showsDebugWindow
        )
    }
}
