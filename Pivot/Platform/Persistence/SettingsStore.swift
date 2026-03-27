import Foundation

protocol SettingsStoring {
    func load() -> UserSettings
    func save(_ settings: UserSettings)
}

struct UserDefaultsSettingsStore: SettingsStoring {
    private let userDefaults: UserDefaults
    private let settingsKey: String
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        userDefaults: UserDefaults = .standard,
        settingsKey: String = "window_switcher.user_settings"
    ) {
        self.userDefaults = userDefaults
        self.settingsKey = settingsKey
    }

    func load() -> UserSettings {
        guard let data = userDefaults.data(forKey: settingsKey) else {
            return .default
        }

        do {
            return try decoder.decode(UserSettings.self, from: data)
        } catch {
            return .default
        }
    }

    func save(_ settings: UserSettings) {
        do {
            let data = try encoder.encode(settings)
            userDefaults.set(data, forKey: settingsKey)
        } catch {
            assertionFailure("Failed to encode user settings: \(error)")
        }
    }
}
