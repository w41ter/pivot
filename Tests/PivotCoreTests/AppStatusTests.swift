import XCTest
@testable import PivotCore

final class AppStatusTests: XCTestCase {
    @MainActor
    func testReadyRequiresAuthorizedAccessibilityAndRegisteredHotkey() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .authorized,
            hotkeyRegistrationStatus: .registered(hotkey: .overlayToggle)
        )

        XCTAssertEqual(coordinator.appStatus, .ready)
    }

    @MainActor
    func testAccessibilityMissingTakesPriorityOverHotkeyAvailability() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .denied,
            hotkeyRegistrationStatus: .unavailable(hotkey: .overlayToggle, reason: "busy")
        )

        XCTAssertEqual(coordinator.appStatus, .accessibilityPermissionMissing)
    }

    @MainActor
    func testInactiveHotkeyIsReflectedWhenPermissionIsAuthorized() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .authorized,
            hotkeyRegistrationStatus: .inactive(hotkey: .overlayToggle)
        )

        XCTAssertEqual(coordinator.appStatus, .hotkeyInactive)
    }

    @MainActor
    func testHotkeyFailureReasonPropagatesIntoSharedAppStatus() {
        let coordinator = StatusCoordinator(
            accessibilityStatus: .authorized,
            hotkeyRegistrationStatus: .inactive(hotkey: .overlayToggle)
        )

        coordinator.updateHotkeyRegistrationStatus(
            .unavailable(hotkey: .overlayToggle, reason: "Shortcut is already in use.")
        )

        XCTAssertEqual(
            coordinator.sharedStatus,
            SharedAppStatus(
                accessibilityStatus: .authorized,
                hotkeyRegistrationStatus: .unavailable(
                    hotkey: .overlayToggle,
                    reason: "Shortcut is already in use."
                )
            )
        )
        XCTAssertEqual(
            coordinator.appStatus,
            .hotkeyUnavailable(reason: "Shortcut is already in use.")
        )
    }

    func testLaunchConfigurationEnablesDebugWindowFromArgumentOrEnvironment() {
        XCTAssertTrue(
            AppLaunchConfiguration(arguments: ["Pivot", "--debug-window"], environment: [:]).showsDebugWindow
        )
        XCTAssertTrue(
            AppLaunchConfiguration(arguments: ["Pivot"], environment: ["PIVOT_DEBUG_WINDOW": "true"]).showsDebugWindow
        )
        XCTAssertTrue(
            AppLaunchConfiguration(
                arguments: ["Pivot"],
                environment: ["WINDOW_SWITCHER_DEBUG_WINDOW": "true"]
            ).showsDebugWindow
        )
        XCTAssertFalse(
            AppLaunchConfiguration(arguments: ["Pivot"], environment: [:]).showsDebugWindow
        )
    }

    func testMenuBarHintUsesStableSharedStatusMessaging() {
        XCTAssertEqual(
            AppStatus.ready.menuBarStatusLine,
            "Status: Ready"
        )
        XCTAssertEqual(
            AppStatus.accessibilityPermissionMissing.menuBarStatusLine,
            "Status: Accessibility Permission Missing"
        )
        XCTAssertEqual(
            AppStatus.hotkeyUnavailable(reason: "Shortcut is already in use.").menuBarStatusLine,
            "Status: Hotkey Unavailable"
        )
        XCTAssertEqual(
            AppStatus.hotkeyUnavailable(reason: "Shortcut is already in use.").menuBarHint,
            "Pivot. Status: Hotkey Unavailable. Shortcut is already in use."
        )
    }
}
