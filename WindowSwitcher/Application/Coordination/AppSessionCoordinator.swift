import AppKit
import Combine
import Foundation

@MainActor
final class AppSessionCoordinator: ObservableObject {
    let appCoordinator: AppCoordinator
    let statusCoordinator: StatusCoordinator
    let settingsCoordinator: SettingsCoordinator
    let launchConfiguration: AppLaunchConfiguration

    private let hotkeyService: GlobalHotkeyListening
    private let settingsWindowOpener: @MainActor () -> Void
    private var cancellables: Set<AnyCancellable> = []
    private var hasStarted = false
    private var startupHotkeyRetryTask: Task<Void, Never>?

    init(
        appCoordinator: AppCoordinator,
        hotkeyService: GlobalHotkeyListening,
        settingsStore: SettingsStoring,
        settingsWindowOpener: @escaping @MainActor () -> Void,
        launchConfiguration: AppLaunchConfiguration,
        statusCoordinator: StatusCoordinator = StatusCoordinator()
    ) {
        self.appCoordinator = appCoordinator
        self.hotkeyService = hotkeyService
        self.settingsWindowOpener = settingsWindowOpener
        self.launchConfiguration = launchConfiguration
        self.statusCoordinator = statusCoordinator
        self.settingsCoordinator = SettingsCoordinator(settingsStore: settingsStore)

        hotkeyService.updateHotkey(settingsCoordinator.settings.hotkey)

        appCoordinator.$accessibilityStatus
            .sink { [weak self] status in
                self?.statusCoordinator.updateAccessibilityStatus(status)
                self?.settingsCoordinator.updateAccessibilityStatus(status)
            }
            .store(in: &cancellables)

        hotkeyService.setRegistrationStatusHandler { [weak self] status in
            self?.statusCoordinator.updateHotkeyRegistrationStatus(status)
            self?.settingsCoordinator.updateHotkeyRegistrationStatus(status)
        }

        statusCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        settingsCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        settingsCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
    }

    func start() {
        guard hasStarted == false else { return }
        hasStarted = true
        appCoordinator.start()
        statusCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        scheduleStartupHotkeyRetryIfNeeded()
        AppLogger.coordination.notice(
            "App session started with status \(self.statusCoordinator.appStatus.displayName, privacy: .public)"
        )
    }

    func retryHotkeyRegistrationIfNeeded() {
        guard hotkeyService.registrationStatus.isRegistered == false else { return }
        hotkeyService.stop()
        hotkeyService.start()
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
    }

    func requestAccessibilityPermission() {
        appCoordinator.requestAccessibilityPermission()
    }

    func refreshAccessibilityStatus() {
        appCoordinator.refreshAccessibilityStatus()
    }

    func updateHotkey(_ hotkey: GlobalHotkey) {
        settingsCoordinator.updateHotkey(hotkey)
        hotkeyService.updateHotkey(hotkey)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        settingsCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
    }

    func openSettingsWindow() {
        settingsWindowOpener()
    }

    private func scheduleStartupHotkeyRetryIfNeeded() {
        startupHotkeyRetryTask?.cancel()
        startupHotkeyRetryTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            self?.retryHotkeyRegistrationIfNeeded()
        }
    }
}
