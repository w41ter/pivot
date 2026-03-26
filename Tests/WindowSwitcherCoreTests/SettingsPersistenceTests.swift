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
            )
        )

        store.save(saved)

        XCTAssertEqual(store.load(), saved)
    }

    @MainActor
    func testSettingsCoordinatorPersistsUpdatedHotkeyAndTracksRegistrationState() {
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
        coordinator.updateHotkeyRegistrationStatus(.unavailable(message: "Shortcut is already in use."))

        XCTAssertEqual(coordinator.settings.hotkey, updatedHotkey)
        XCTAssertEqual(store.load().hotkey, updatedHotkey)
        XCTAssertEqual(
            coordinator.hotkeyRegistrationStatus,
            .unavailable(message: "Shortcut is already in use.")
        )
    }
}
