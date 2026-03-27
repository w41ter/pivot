import Combine
import Foundation

@MainActor
final class SettingsCoordinator: ObservableObject {
    @Published private(set) var settings: UserSettings

    private let settingsStore: SettingsStoring

    init(settingsStore: SettingsStoring) {
        self.settingsStore = settingsStore
        self.settings = settingsStore.load()
    }

    func updateHotkey(_ hotkey: GlobalHotkey) {
        guard settings.hotkey != hotkey else { return }
        settings.hotkey = hotkey
        settingsStore.save(settings)
    }

    func updateRuntimeSettings(_ runtime: RuntimeSettings) {
        guard settings.runtime != runtime else { return }
        settings.runtime = runtime
        settingsStore.save(settings)
    }
}
