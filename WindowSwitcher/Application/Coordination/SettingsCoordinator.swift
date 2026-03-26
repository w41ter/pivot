import Combine
import Foundation

@MainActor
final class SettingsCoordinator: ObservableObject {
    @Published private(set) var settings: UserSettings
    @Published private(set) var accessibilityStatus: AccessibilityStatus
    @Published private(set) var hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus

    private let settingsStore: SettingsStoring

    init(
        settingsStore: SettingsStoring,
        accessibilityStatus: AccessibilityStatus = .notDetermined,
        hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus = .inactive
    ) {
        self.settingsStore = settingsStore
        self.settings = settingsStore.load()
        self.accessibilityStatus = accessibilityStatus
        self.hotkeyRegistrationStatus = hotkeyRegistrationStatus
    }

    func updateAccessibilityStatus(_ status: AccessibilityStatus) {
        accessibilityStatus = status
    }

    func updateHotkeyRegistrationStatus(_ status: GlobalHotkeyRegistrationStatus) {
        hotkeyRegistrationStatus = status
    }

    func updateHotkey(_ hotkey: GlobalHotkey) {
        guard settings.hotkey != hotkey else { return }
        settings.hotkey = hotkey
        settingsStore.save(settings)
    }
}
