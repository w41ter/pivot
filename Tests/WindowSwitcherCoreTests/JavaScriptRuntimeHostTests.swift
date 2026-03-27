import XCTest
@testable import WindowSwitcherCore

final class JavaScriptRuntimeHostTests: XCTestCase {
    @MainActor
    func testHostLoadsScriptAndForwardsConsoleLogsWhenEnabled() throws {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)
        registry.start()
        let windowMutationService = TestWindowMutationService()
        var logs: [String] = []
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: windowMutationService,
            consoleLogger: { logs.append($0) }
        )
        let scriptURL = try makeScript(
            """
            console.log("runtime ready");
            """
        )

        try host.loadScript(
            from: scriptURL.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: true)
        )

        XCTAssertTrue(host.isLoaded)
        XCTAssertEqual(logs, ["runtime ready"])
        XCTAssertTrue(registry.registrations(in: .runtime).isEmpty)
    }

    @MainActor
    func testHostReportsJavaScriptExceptions() throws {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        registry.start()
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: TestWindowMutationService()
        )
        let scriptURL = try makeScript(
            """
            throw new Error("boom");
            """
        )

        XCTAssertThrowsError(
            try host.loadScript(
                from: scriptURL.path,
                options: RuntimeHostLoadOptions(forwardConsoleLogs: false)
            )
        ) { error in
            guard case let RuntimeLoadError.loadFailed(message) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertTrue(message.contains("boom"))
        }
    }

    @MainActor
    func testHostRegistersMultipleHotkeysAndInvokesCallbacks() throws {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)
        registry.start()
        var logs: [String] = []
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: TestWindowMutationService(),
            consoleLogger: { logs.append($0) }
        )
        let scriptURL = try makeScript(
            """
            this.launcher.hotkey.register("option+a", function() { console.log("first"); });
            this.launcher.hotkey.register("shift+b", function() { console.log("second"); });
            """
        )

        try host.loadScript(
            from: scriptURL.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: true)
        )

        XCTAssertEqual(registry.registrations(in: .runtime).count, 2)

        registrar.invoke(identifier: 1)
        registrar.invoke(identifier: 2)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        XCTAssertEqual(logs, ["first", "second"])
    }

    @MainActor
    func testHostSupportsArrowKeysInRuntimeHotkeys() throws {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)
        registry.start()
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: TestWindowMutationService()
        )
        let scriptURL = try makeScript(
            """
            this.launcher.hotkey.register("option+shift+up", function() {});
            this.launcher.hotkey.register("option+shift+down", function() {});
            this.launcher.hotkey.register("option+shift+left", function() {});
            this.launcher.hotkey.register("option+shift+right", function() {});
            """
        )

        try host.loadScript(
            from: scriptURL.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: false)
        )

        XCTAssertEqual(
            registry.registrations(in: .runtime).map(\.hotkey),
            [
                GlobalHotkey(key: .up, modifiers: [.option, .shift]),
                GlobalHotkey(key: .down, modifiers: [.option, .shift]),
                GlobalHotkey(key: .left, modifiers: [.option, .shift]),
                GlobalHotkey(key: .right, modifiers: [.option, .shift])
            ]
        )
    }

    @MainActor
    func testHostReloadRemovesPreviousRuntimeHotkeys() throws {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)
        registry.start()
        var logs: [String] = []
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: TestWindowMutationService(),
            consoleLogger: { logs.append($0) }
        )
        let firstScript = try makeScript(
            """
            this.launcher.hotkey.register("option+a", function() { console.log("old"); });
            """
        )
        let secondScript = try makeScript(
            """
            this.launcher.hotkey.register("option+b", function() { console.log("new"); });
            """
        )

        try host.loadScript(
            from: firstScript.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: true)
        )
        try host.reloadScript(
            from: secondScript.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: true)
        )

        XCTAssertEqual(registry.registrations(in: .runtime).count, 1)
        XCTAssertEqual(registry.registrations(in: .runtime).first?.hotkey, GlobalHotkey(key: .b, modifiers: [.option]))

        registrar.invoke(identifier: 1)
        registrar.invoke(identifier: 2)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))

        XCTAssertEqual(logs, ["new"])
    }

    @MainActor
    func testHostReloadReplacesRuntimeHotkeysWithoutTouchingLauncherRegistration() throws {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)
        registry.start()
        let launcherToken = registry.register(.overlayToggle, namespace: .launcher) {}
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: TestWindowMutationService()
        )
        let firstScript = try makeScript(
            """
            this.launcher.hotkey.register("option+a", function() {});
            """
        )
        let secondScript = try makeScript(
            """
            this.launcher.hotkey.register("shift+b", function() {});
            """
        )

        try host.loadScript(
            from: firstScript.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: false)
        )
        try host.reloadScript(
            from: secondScript.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: false)
        )

        XCTAssertEqual(registry.registrations(in: .launcher).map(\.token), [launcherToken])
        XCTAssertEqual(registry.registrations(in: .runtime).count, 1)
        XCTAssertEqual(
            registry.registrations(in: .runtime).first?.hotkey,
            GlobalHotkey(key: .b, modifiers: [.shift])
        )
    }

    @MainActor
    func testHostExposesWindowMutationAPI() throws {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        registry.start()
        let windowMutationService = TestWindowMutationService()
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: windowMutationService
        )
        let scriptURL = try makeScript(
            """
            this.launcher.window.moveFocusedToDisplay("left");
            this.launcher.window.maximizeFocused();
            this.launcher.window.restoreFocused();
            this.launcher.window.toggleMaximizeFocused();
            """
        )

        try host.loadScript(
            from: scriptURL.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: false)
        )

        XCTAssertEqual(
            windowMutationService.operations,
            [.move(.left), .maximize, .restore, .toggleMaximize]
        )
    }

    @MainActor
    func testHostReportsWindowMutationFailuresThroughRuntimeErrorHandler() throws {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        registry.start()
        let windowMutationService = TestWindowMutationService()
        windowMutationService.error = AXWindowMutationError.accessibilityPermissionDenied
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: windowMutationService
        )
        var reportedErrors: [RuntimeLoadError] = []
        host.onRuntimeError = { reportedErrors.append($0) }
        let scriptURL = try makeScript(
            """
            this.launcher.window.maximizeFocused();
            """
        )

        XCTAssertThrowsError(
            try host.loadScript(
                from: scriptURL.path,
                options: RuntimeHostLoadOptions(forwardConsoleLogs: false)
            )
        ) { error in
            guard case let RuntimeLoadError.loadFailed(message) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertTrue(message.contains("Accessibility permission is required"))
        }
        XCTAssertEqual(reportedErrors.count, 1)
        guard case let .loadFailed(message) = reportedErrors.first else {
            return XCTFail("Missing runtime error")
        }
        XCTAssertTrue(message.contains("Accessibility permission is required"))
    }

    @MainActor
    func testHostNotifiesJavaScriptErrorHandlerForRecoverableAPIErrors() throws {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        registry.start()
        let windowMutationService = TestWindowMutationService()
        windowMutationService.error = AXWindowMutationError.unsupportedOperation(
            reason: "The focused window cannot be resized."
        )
        var logs: [String] = []
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: windowMutationService,
            consoleLogger: { logs.append($0) }
        )
        let scriptURL = try makeScript(
            """
            launcher.runtime.onError(function (error) {
                console.log(error.code + ":" + error.operation + ":" + error.message);
            });

            try {
                launcher.window.maximizeFocused();
            } catch (error) {
                console.log("handled");
            }
            """
        )

        try host.loadScript(
            from: scriptURL.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: true)
        )

        XCTAssertTrue(host.isLoaded)
        XCTAssertEqual(
            logs,
            [
                "[error] window.maximizeFocused: The focused window cannot be resized.",
                "unsupported_operation:window.maximizeFocused:The focused window cannot be resized.",
                "handled"
            ]
        )
    }

    @MainActor
    func testHostExposesSystemAlertSoundAPI() throws {
        let registry = HotkeyRegistry(registrar: TestHotkeyRegistrar())
        registry.start()
        var logs: [String] = []
        let host = JavaScriptRuntimeHost(
            hotkeyRegistry: registry,
            windowMutationService: TestWindowMutationService(),
            consoleLogger: { logs.append($0) }
        )
        let scriptURL = try makeScript(
            """
            console.log(typeof launcher.system.playAlertSound);
            """
        )

        try host.loadScript(
            from: scriptURL.path,
            options: RuntimeHostLoadOptions(forwardConsoleLogs: true)
        )

        XCTAssertEqual(logs, ["function"])
    }

    private func makeScript(_ contents: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent("runtime.js")
        try contents.write(to: fileURL, atomically: true, encoding: .utf8)
        return fileURL
    }
}
