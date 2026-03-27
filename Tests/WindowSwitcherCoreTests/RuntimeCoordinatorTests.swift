import XCTest
@testable import WindowSwitcherCore

final class RuntimeCoordinatorTests: XCTestCase {
    @MainActor
    func testCoordinatorStartsDisabledWhenRuntimeIsDisabled() {
        let coordinator = RuntimeCoordinator(
            settings: .default,
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar())
        )

        coordinator.start()

        XCTAssertEqual(coordinator.status, RuntimeStatus.disabled)
        XCTAssertTrue(coordinator.scriptHotkeys.isEmpty)
    }

    @MainActor
    func testCoordinatorKeepsEnabledRuntimeStoppedWhenScriptPathIsMissing() {
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: nil,
                autoReload: true,
                showConsoleLogs: true
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar())
        )

        coordinator.start()

        XCTAssertEqual(coordinator.status, RuntimeStatus.stopped(scriptFilePath: nil))
    }

    @MainActor
    func testCoordinatorReloadReportsMissingScriptPathAsFailure() {
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "  ",
                autoReload: true,
                showConsoleLogs: true
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar())
        )

        coordinator.reload()

        XCTAssertEqual(
            coordinator.status,
            RuntimeStatus.failed(
                scriptFilePath: nil,
                error: RuntimeLoadError.missingScriptFilePath
            )
        )
    }

    @MainActor
    func testCoordinatorApplySettingsUpdatesConfiguredScriptPath() {
        let coordinator = RuntimeCoordinator(
            settings: .default,
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar())
        )

        coordinator.applySettings(
            RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: false,
                showConsoleLogs: false
            )
        )

        XCTAssertEqual(coordinator.status, RuntimeStatus.stopped(scriptFilePath: "/tmp/runtime.js"))
    }

    @MainActor
    func testCoordinatorStopClearsRuntimeHotkeys() {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        registry.start()
        registry.register(
            GlobalHotkey(key: .k, modifiers: [.command]),
            namespace: HotkeyNamespace.runtime
        ) {}
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: true,
                showConsoleLogs: true
            ),
            hotkeyRegistry: registry
        )

        coordinator.stop()

        XCTAssertTrue(coordinator.scriptHotkeys.isEmpty)
        XCTAssertTrue(registry.registrations(in: HotkeyNamespace.runtime).isEmpty)
        XCTAssertEqual(coordinator.status, RuntimeStatus.stopped(scriptFilePath: "/tmp/runtime.js"))
    }
}
