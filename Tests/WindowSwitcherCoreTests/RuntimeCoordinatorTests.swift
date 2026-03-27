import XCTest
@testable import WindowSwitcherCore

final class RuntimeCoordinatorTests: XCTestCase {
    @MainActor
    func testCoordinatorStartsDisabledWhenRuntimeIsDisabled() {
        let coordinator = RuntimeCoordinator(
            settings: .default,
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: TestJavaScriptRuntimeHost()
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
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: TestJavaScriptRuntimeHost()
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
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: TestJavaScriptRuntimeHost()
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
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: .default,
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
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
        XCTAssertEqual(host.stopCallCount, 0)
    }

    @MainActor
    func testCoordinatorStopClearsRuntimeHotkeys() {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        let host = TestJavaScriptRuntimeHost()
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
            hotkeyRegistry: registry,
            runtimeHost: host
        )

        coordinator.stop()

        XCTAssertTrue(coordinator.scriptHotkeys.isEmpty)
        XCTAssertEqual(host.stopCallCount, 1)
        XCTAssertEqual(coordinator.status, RuntimeStatus.stopped(scriptFilePath: "/tmp/runtime.js"))
    }

    @MainActor
    func testCoordinatorReloadTransitionsToRunningWhenHostLoadsScript() {
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: true,
                showConsoleLogs: false
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        coordinator.reload()

        XCTAssertEqual(host.loadCalls.count, 1)
        XCTAssertEqual(host.loadCalls.first?.path, "/tmp/runtime.js")
        XCTAssertEqual(host.loadCalls.first?.options, RuntimeHostLoadOptions(forwardConsoleLogs: false))
        XCTAssertEqual(coordinator.status, .running(scriptFilePath: "/tmp/runtime.js"))
    }

    @MainActor
    func testCoordinatorReloadReportsHostLoadFailures() {
        let host = TestJavaScriptRuntimeHost()
        host.loadError = .loadFailed(message: "boom")
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: true,
                showConsoleLogs: true
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        coordinator.reload()

        XCTAssertEqual(coordinator.status, .failed(scriptFilePath: "/tmp/runtime.js", error: .loadFailed(message: "boom")))
    }

    @MainActor
    func testCoordinatorConsumesAsyncRuntimeErrorsFromHost() {
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: true,
                showConsoleLogs: true
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        host.onRuntimeError?(.loadFailed(message: "callback failed"))

        XCTAssertEqual(
            coordinator.status,
            .failed(scriptFilePath: "/tmp/runtime.js", error: .loadFailed(message: "callback failed"))
        )
    }
}
