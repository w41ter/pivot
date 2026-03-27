import XCTest
@testable import WindowSwitcherCore

final class HotkeyRegistryTests: XCTestCase {
    @MainActor
    func testRegistryRegistersMultipleHotkeysAcrossNamespaces() {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)

        registry.start()
        let launcherToken = registry.register(GlobalHotkey.overlayToggle, namespace: HotkeyNamespace.launcher) {}
        let runtimeToken = registry.register(
            GlobalHotkey(key: .k, modifiers: [.command, .shift]),
            namespace: HotkeyNamespace.runtime
        ) {}

        XCTAssertEqual(registry.registrations.count, 2)
        XCTAssertEqual(
            registry.registration(for: launcherToken)?.status,
            HotkeyRegistrationStatus.registered(hotkey: GlobalHotkey.overlayToggle)
        )
        XCTAssertEqual(
            registry.registration(for: runtimeToken)?.status,
            HotkeyRegistrationStatus.registered(hotkey: GlobalHotkey(key: .k, modifiers: [.command, .shift]))
        )
    }

    @MainActor
    func testRegistryLeavesSuccessfulHotkeysRegisteredWhenAnotherConflicts() {
        let conflictingHotkey = GlobalHotkey(key: .j, modifiers: [.command])
        let registrar = TestHotkeyRegistrar(failingHotkeys: [conflictingHotkey])
        let registry = HotkeyRegistry(registrar: registrar)

        registry.start()
        let firstToken = registry.register(GlobalHotkey.overlayToggle, namespace: HotkeyNamespace.launcher) {}
        let secondToken = registry.register(conflictingHotkey, namespace: HotkeyNamespace.runtime) {}

        XCTAssertEqual(
            registry.registration(for: firstToken)?.status,
            HotkeyRegistrationStatus.registered(hotkey: GlobalHotkey.overlayToggle)
        )
        XCTAssertEqual(
            registry.registration(for: secondToken)?.status,
            HotkeyRegistrationStatus.unavailable(
                hotkey: conflictingHotkey,
                reason: "The hotkey Command+J could not be registered."
            )
        )
    }

    @MainActor
    func testRegistryCanUnregisterSingleHotkeyByToken() {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)

        registry.start()
        let firstToken = registry.register(GlobalHotkey.overlayToggle, namespace: HotkeyNamespace.launcher) {}
        let secondToken = registry.register(
            GlobalHotkey(key: .k, modifiers: [.option, .shift]),
            namespace: HotkeyNamespace.runtime
        ) {}

        registry.unregister(token: secondToken)

        XCTAssertNotNil(registry.registration(for: firstToken))
        XCTAssertNil(registry.registration(for: secondToken))
        XCTAssertEqual(registrar.unregisterCalls, [2])
    }

    @MainActor
    func testRegistryCanReplaceRuntimeNamespaceWithoutTouchingLauncher() {
        let registrar = TestHotkeyRegistrar()
        let registry = HotkeyRegistry(registrar: registrar)

        registry.start()
        let launcherToken = registry.register(GlobalHotkey.overlayToggle, namespace: HotkeyNamespace.launcher) {}
        let oldRuntimeToken = registry.register(
            GlobalHotkey(key: .j, modifiers: [.option]),
            namespace: HotkeyNamespace.runtime
        ) {}

        let replacementTokens = registry.replaceRegistrations(
            in: HotkeyNamespace.runtime,
            with: [
                HotkeyRegistrationRequest(
                    hotkey: GlobalHotkey(key: .k, modifiers: [.control, .option]),
                    handler: {}
                ),
                HotkeyRegistrationRequest(
                    hotkey: GlobalHotkey(key: .l, modifiers: [.command, .shift]),
                    handler: {}
                )
            ]
        )

        XCTAssertEqual(
            registry.registration(for: launcherToken)?.status,
            HotkeyRegistrationStatus.registered(hotkey: GlobalHotkey.overlayToggle)
        )
        XCTAssertNil(registry.registration(for: oldRuntimeToken))
        XCTAssertEqual(replacementTokens.count, 2)
        XCTAssertEqual(registry.registrations(in: HotkeyNamespace.runtime).count, 2)
    }

    @MainActor
    func testRuntimeConflictDoesNotDisplaceLauncherHotkey() {
        let registrar = TestHotkeyRegistrar(enforcesUniqueHotkeys: true)
        let registry = HotkeyRegistry(registrar: registrar)

        registry.start()
        let launcherToken = registry.register(GlobalHotkey.overlayToggle, namespace: .launcher) {}
        let runtimeToken = registry.register(GlobalHotkey.overlayToggle, namespace: .runtime) {}

        XCTAssertEqual(
            registry.registration(for: launcherToken)?.status,
            .registered(hotkey: .overlayToggle)
        )
        XCTAssertEqual(
            registry.registration(for: runtimeToken)?.status,
            .unavailable(
                hotkey: .overlayToggle,
                reason: "The hotkey Option+Space is already registered."
            )
        )
    }
}
