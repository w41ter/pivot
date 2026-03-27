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
    func testCoordinatorAutoLoadsConfiguredScriptOnStart() {
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: false,
                showConsoleLogs: true
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        coordinator.start()

        XCTAssertEqual(host.loadCalls.count, 1)
        XCTAssertEqual(coordinator.status, .running(scriptFilePath: "/tmp/runtime.js"))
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
    func testCoordinatorApplySettingsReloadsWhenEnabledPathChangesAndAutoReloadIsOn() {
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/original.js",
                autoReload: true,
                showConsoleLogs: false
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        coordinator.start()
        coordinator.applySettings(
            RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/updated.js",
                autoReload: true,
                showConsoleLogs: false
            )
        )

        XCTAssertEqual(host.loadCalls.map { $0.path }, ["/tmp/original.js", "/tmp/updated.js"])
        XCTAssertEqual(coordinator.status, .running(scriptFilePath: "/tmp/updated.js"))
    }

    @MainActor
    func testCoordinatorApplySettingsStopsRunningRuntimeWhenPathChangesWithoutAutoReload() {
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/original.js",
                autoReload: true,
                showConsoleLogs: true
            ),
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        coordinator.start()
        coordinator.applySettings(
            RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/updated.js",
                autoReload: false,
                showConsoleLogs: true
            )
        )

        XCTAssertEqual(host.loadCalls.map { $0.path }, ["/tmp/original.js"])
        XCTAssertEqual(host.stopCallCount, 2)
        XCTAssertEqual(coordinator.status, .stopped(scriptFilePath: "/tmp/updated.js"))
    }

    @MainActor
    func testCoordinatorApplySettingsStopsWhenRuntimeIsDisabled() {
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

        coordinator.start()
        coordinator.applySettings(
            RuntimeSettings(
                isEnabled: false,
                scriptFilePath: "/tmp/runtime.js",
                autoReload: true,
                showConsoleLogs: true
            )
        )

        XCTAssertEqual(coordinator.status, .disabled)
        XCTAssertEqual(host.stopCallCount, 2)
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

    @MainActor
    func testCoordinatorStoresRecentRuntimeLogLines() {
        let host = TestJavaScriptRuntimeHost()
        let coordinator = RuntimeCoordinator(
            settings: .default,
            hotkeyRegistry: HotkeyRegistry(registrar: TestHotkeyRegistrar()),
            runtimeHost: host
        )

        host.onLogMessage?("runtime ready")
        host.onLogMessage?("[error] window.maximizeFocused: unsupported")

        XCTAssertEqual(
            coordinator.recentLogText,
            """
            runtime ready
            [error] window.maximizeFocused: unsupported
            """
        )

        coordinator.clearRecentLogs()

        XCTAssertEqual(coordinator.recentLogText, "")
    }
}
