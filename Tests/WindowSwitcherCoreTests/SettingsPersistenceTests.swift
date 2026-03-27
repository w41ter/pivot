import Foundation
import XCTest
@testable import WindowSwitcherCore

final class SettingsPersistenceTests: XCTestCase {
    func testUserDefaultsSettingsStoreRoundTripsHotkey() {
        let suiteName = "WindowSwitcherCoreTests.Settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let store = UserDefaultsSettingsStore(
            userDefaults: defaults,
            settingsKey: "settings"
        )
        let saved = UserSettings(
            hotkey: GlobalHotkey(
                key: .k,
                modifiers: [.command, .shift]
            ),
            runtime: RuntimeSettings(
                isEnabled: true,
                scriptFilePath: "/tmp/switch.js",
                autoReload: false,
                showConsoleLogs: false
            )
        )

        store.save(saved)

        XCTAssertEqual(store.load(), saved)
    }

    func testUserDefaultsSettingsStoreLoadsLegacySettingsWithoutRuntimePayload() throws {
        let suiteName = "WindowSwitcherCoreTests.LegacySettings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let legacyPayload = """
        {
          "hotkey": {
            "key": "j",
            "modifiers": 4096
          }
        }
        """.data(using: .utf8)!
        defaults.set(legacyPayload, forKey: "settings")

        let store = UserDefaultsSettingsStore(
            userDefaults: defaults,
            settingsKey: "settings"
        )

        XCTAssertEqual(
            store.load(),
            UserSettings(
                hotkey: GlobalHotkey(key: .j, modifiers: [.control]),
                runtime: .default
            )
        )
    }

    @MainActor
    func testSettingsCoordinatorPersistsUpdatedHotkey() {
        let suiteName = "WindowSwitcherCoreTests.SettingsCoordinator.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let store = UserDefaultsSettingsStore(
            userDefaults: defaults,
            settingsKey: "settings"
        )
        let coordinator = SettingsCoordinator(settingsStore: store)
        let updatedHotkey = GlobalHotkey(
            key: .j,
            modifiers: [.control, .option]
        )

        coordinator.updateHotkey(updatedHotkey)

        XCTAssertEqual(coordinator.settings.hotkey, updatedHotkey)
        XCTAssertEqual(store.load().hotkey, updatedHotkey)
    }

    @MainActor
    func testSettingsCoordinatorPersistsUpdatedRuntimeSettings() {
        let suiteName = "WindowSwitcherCoreTests.RuntimeSettingsCoordinator.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let store = UserDefaultsSettingsStore(
            userDefaults: defaults,
            settingsKey: "settings"
        )
        let coordinator = SettingsCoordinator(settingsStore: store)
        let runtime = RuntimeSettings(
            isEnabled: true,
            scriptFilePath: "/Users/patrick/.switch/runtime.js",
            autoReload: false,
            showConsoleLogs: false
        )

        coordinator.updateRuntimeSettings(runtime)

        XCTAssertEqual(coordinator.settings.runtime, runtime)
        XCTAssertEqual(store.load().runtime, runtime)
    }
}
