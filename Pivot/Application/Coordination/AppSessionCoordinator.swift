import AppKit
import Combine
import Foundation

@MainActor
final class AppSessionCoordinator: ObservableObject {
    enum SettingsOpenSource: String {
        case launcherCommand = "launcher-command"
        case menuBar = "menu-bar"
        case external = "external"
    }

    enum RuntimeOpenSource: String {
        case launcherCommand = "launcher-command"
        case menuBar = "menu-bar"
        case settings = "settings"
        case external = "external"
    }

    let appCoordinator: AppCoordinator
    let statusCoordinator: StatusCoordinator
    let settingsCoordinator: SettingsCoordinator
    let runtimeCoordinator: RuntimeCoordinator
    let launchConfiguration: AppLaunchConfiguration

    private let hotkeyService: GlobalHotkeyListening
    private let settingsWindowOpener: @MainActor () -> Void
    private let runtimeWindowOpener: @MainActor () -> Void
    private var cancellables: Set<AnyCancellable> = []
    private var hasStarted = false
    private var startupHotkeyRetryTask: Task<Void, Never>?

    init(
        appCoordinator: AppCoordinator,
        hotkeyService: GlobalHotkeyListening,
        settingsCoordinator: SettingsCoordinator,
        runtimeCoordinator: RuntimeCoordinator,
        settingsWindowOpener: @escaping @MainActor () -> Void,
        runtimeWindowOpener: @escaping @MainActor () -> Void,
        launchConfiguration: AppLaunchConfiguration,
        statusCoordinator: StatusCoordinator = StatusCoordinator()
    ) {
        self.appCoordinator = appCoordinator
        self.hotkeyService = hotkeyService
        self.settingsWindowOpener = settingsWindowOpener
        self.runtimeWindowOpener = runtimeWindowOpener
        self.launchConfiguration = launchConfiguration
        self.statusCoordinator = statusCoordinator
        self.settingsCoordinator = settingsCoordinator
        self.runtimeCoordinator = runtimeCoordinator

        hotkeyService.updateHotkey(settingsCoordinator.settings.hotkey)

        appCoordinator.$accessibilityStatus
            .sink { [weak self] status in
                self?.statusCoordinator.updateAccessibilityStatus(status)
                guard let self else { return }
                self.appCoordinator.updateSharedAppStatus(self.statusCoordinator.sharedStatus)
            }
            .store(in: &cancellables)

        hotkeyService.setRegistrationStatusHandler { [weak self] status in
            guard let self else { return }
            self.statusCoordinator.updateHotkeyRegistrationStatus(status)
            self.appCoordinator.updateSharedAppStatus(self.statusCoordinator.sharedStatus)
        }

        statusCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        appCoordinator.updateSharedAppStatus(statusCoordinator.sharedStatus)
    }

    func start() {
        guard hasStarted == false else { return }
        hasStarted = true
        appCoordinator.start()
        runtimeCoordinator.start()
        statusCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        appCoordinator.updateSharedAppStatus(statusCoordinator.sharedStatus)
        scheduleStartupHotkeyRetryIfNeeded()
        AppLogger.coordination.notice(
            "App session started with status \(self.statusCoordinator.appStatus.displayName, privacy: .public)"
        )
    }

    func retryHotkeyRegistrationIfNeeded() {
        guard hotkeyService.registrationStatus.isRegistered == false else { return }
        AppLogger.coordination.notice(
            "Retrying hotkey registration for \(self.hotkeyService.hotkey.displayName, privacy: .public)"
        )
        hotkeyService.stop()
        hotkeyService.start()
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        appCoordinator.updateSharedAppStatus(statusCoordinator.sharedStatus)
    }

    func requestAccessibilityPermission() {
        appCoordinator.requestAccessibilityPermission()
        syncSharedAppStatus()
    }

    func refreshAccessibilityStatus() {
        appCoordinator.refreshAccessibilityStatus()
        syncSharedAppStatus()
    }

    func handleApplicationDidBecomeActive() {
        refreshAccessibilityStatus()
        retryHotkeyRegistrationIfNeeded()
    }

    func updateHotkey(_ hotkey: GlobalHotkey) {
        AppLogger.coordination.notice(
            "Applying hotkey update to \(hotkey.displayName, privacy: .public)"
        )
        settingsCoordinator.updateHotkey(hotkey)
        hotkeyService.updateHotkey(hotkey)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
        appCoordinator.updateSharedAppStatus(statusCoordinator.sharedStatus)
    }

    func openSettingsWindow(source: SettingsOpenSource = .external) {
        AppLogger.coordination.info(
            "Opening settings window from \(source.rawValue, privacy: .public)"
        )
        settingsWindowOpener()
    }

    func openRuntimeWindow(source: RuntimeOpenSource = .external) {
        AppLogger.coordination.info(
            "Opening runtime window from \(source.rawValue, privacy: .public)"
        )
        runtimeWindowOpener()
    }

    func updateRuntimeSettings(_ runtime: RuntimeSettings) {
        settingsCoordinator.updateRuntimeSettings(runtime)
        runtimeCoordinator.applySettings(runtime)
    }

    func reloadRuntime() {
        runtimeCoordinator.reload()
    }

    func stopRuntime() {
        runtimeCoordinator.stop()
    }

    private func scheduleStartupHotkeyRetryIfNeeded() {
        startupHotkeyRetryTask?.cancel()
        startupHotkeyRetryTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            self?.retryHotkeyRegistrationIfNeeded()
        }
    }

    private func syncSharedAppStatus() {
        statusCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        appCoordinator.updateSharedAppStatus(statusCoordinator.sharedStatus)
    }
}
