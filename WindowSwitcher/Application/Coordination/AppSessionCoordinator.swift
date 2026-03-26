import AppKit
import Combine
import Foundation

@MainActor
final class AppSessionCoordinator: ObservableObject {
    let appCoordinator: AppCoordinator
    let statusCoordinator: StatusCoordinator
    let launchConfiguration: AppLaunchConfiguration

    private let hotkeyService: GlobalHotkeyListening
    private var cancellables: Set<AnyCancellable> = []
    private var hasStarted = false
    private var startupHotkeyRetryTask: Task<Void, Never>?

    init(
        appCoordinator: AppCoordinator,
        hotkeyService: GlobalHotkeyListening,
        launchConfiguration: AppLaunchConfiguration,
        statusCoordinator: StatusCoordinator = StatusCoordinator()
    ) {
        self.appCoordinator = appCoordinator
        self.hotkeyService = hotkeyService
        self.launchConfiguration = launchConfiguration
        self.statusCoordinator = statusCoordinator

        appCoordinator.$accessibilityStatus
            .sink { [weak self] status in
                self?.statusCoordinator.updateAccessibilityStatus(status)
            }
            .store(in: &cancellables)

        hotkeyService.setRegistrationStatusHandler { [weak self] status in
            self?.statusCoordinator.updateHotkeyRegistrationStatus(status)
        }

        statusCoordinator.updateAccessibilityStatus(appCoordinator.accessibilityStatus)
        statusCoordinator.updateHotkeyRegistrationStatus(hotkeyService.registrationStatus)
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

    private func scheduleStartupHotkeyRetryIfNeeded() {
        startupHotkeyRetryTask?.cancel()
        startupHotkeyRetryTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            await self?.retryHotkeyRegistrationIfNeeded()
        }
    }
}
