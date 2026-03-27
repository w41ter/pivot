import AppKit
import Combine
import Foundation

@MainActor
protocol AppCoordinating: AnyObject {
    func start()
    func toggleOverlay()
    func openSettingsWindow()
    func requestAccessibilityPermission()
    func refreshAccessibilityStatus()
    func refreshDiscoveredWindows()
    func activateWindow(_ window: WindowRecord)
    func resetOverlay()
}

@MainActor
final class AppCoordinator: ObservableObject, AppCoordinating {
    @Published private(set) var launcherState: LauncherState = .initial()
    @Published private(set) var isLauncherVisible = false
    @Published private(set) var accessibilityStatus: AccessibilityStatus = .notDetermined

    var hotkeyDisplayName: String { hotkeyService.hotkey.displayName }
    let launcherViewModel: LauncherViewModel
    private(set) var sharedAppStatus: SharedAppStatus

    private let overlayPresenter: OverlayPresenting
    private let permissionService: PermissionChecking
    private let hotkeyService: GlobalHotkeyListening
    private let screenService: ScreenProviding
    private let windowDiscoveryService: WindowDiscovering
    private let metadataResolver: WindowMetadataResolving
    private let windowActivationService: WindowActivating
    private let settingsOpener: @MainActor () -> Void
    private let historyStore: InMemoryUsageHistoryStore

    private var cancellables: Set<AnyCancellable> = []
    private var hasStarted = false

    init(
        overlayPresenter: OverlayPresenting,
        permissionService: PermissionChecking,
        hotkeyService: GlobalHotkeyListening,
        screenService: ScreenProviding,
        windowDiscoveryService: WindowDiscovering,
        metadataResolver: WindowMetadataResolving,
        windowActivationService: WindowActivating,
        settingsOpener: @escaping @MainActor () -> Void
    ) {
        self.overlayPresenter = overlayPresenter
        self.permissionService = permissionService
        self.hotkeyService = hotkeyService
        self.screenService = screenService
        self.windowDiscoveryService = windowDiscoveryService
        self.metadataResolver = metadataResolver
        self.windowActivationService = windowActivationService
        self.settingsOpener = settingsOpener
        self.sharedAppStatus = SharedAppStatus(
            accessibilityStatus: permissionService.accessibilityStatus(),
            hotkeyRegistrationStatus: hotkeyService.registrationStatus
        )

        let historyStore = InMemoryUsageHistoryStore()
        self.historyStore = historyStore
        self.launcherViewModel = LauncherViewModel(
            initialPermissionState: permissionService.accessibilityStatus(),
            initialSharedAppStatus: sharedAppStatus,
            searchUseCase: SearchUseCase(historyStore: historyStore),
            permissionStatusProvider: { permissionService.accessibilityStatus() },
            permissionRequester: { permissionService.requestAccessibilityPermission() },
            settingsOpener: { settingsOpener() },
            windowActivator: { try windowActivationService.activate(window: $0) },
            activationRecorder: { windowID, queryFingerprint, date in
                historyStore.recordActivation(windowID: windowID, queryFingerprint: queryFingerprint, at: date)
            },
            onDismissRequested: {
                // overlayPresenter.hide()
            }
        )

        launcherViewModel.$state
            .sink { [weak self] state in
                guard let self else { return }
                self.launcherState = state
                self.overlayPresenter.render(state: state)
            }
            .store(in: &cancellables)

        launcherViewModel.$isVisible
            .sink { [weak self] isVisible in
                guard let self else { return }
                self.isLauncherVisible = isVisible

                if isVisible {
                    self.overlayPresenter.show()
                } else {
                    self.overlayPresenter.hide()
                }
            }
            .store(in: &cancellables)

        self.accessibilityStatus = permissionService.accessibilityStatus()
        self.launcherState = launcherViewModel.state
        self.isLauncherVisible = launcherViewModel.isVisible
    }

    func updateSharedAppStatus(_ sharedAppStatus: SharedAppStatus) {
        self.sharedAppStatus = sharedAppStatus
        launcherViewModel.updateSharedAppStatus(sharedAppStatus)
    }

    func start() {
        guard hasStarted == false else { return }

        hasStarted = true
        hotkeyService.setHandler { [weak self] in
            self?.toggleOverlay()
        }
        hotkeyService.start()
        refreshAccessibilityStatus()
        overlayPresenter.render(state: launcherState)
        overlayPresenter.hide()
        isLauncherVisible = false

        AppLogger.coordination.notice(
            """
            App coordinator started with accessibility status \
            \(self.accessibilityStatus.displayName, privacy: .public) and hotkey \
            \(self.hotkeyService.hotkey.displayName, privacy: .public)
            """
        )
    }

    func toggleOverlay() {
        if isLauncherVisible {
            launcherViewModel.dismiss()
            AppLogger.coordination.info("Overlay hidden from coordinator")
            return
        }

        showOverlay()
    }

    func openSettingsWindow() {
        settingsOpener()
    }

    func requestAccessibilityPermission() {
        permissionService.requestAccessibilityPermission()
        refreshAccessibilityStatus()

        guard isLauncherVisible else { return }

        if accessibilityStatus == .authorized {
            refreshDiscoveredWindows()
        } else {
            launcherViewModel.present(
                windows: [],
                inputText: launcherState.inputText,
                permissionState: accessibilityStatus
            )
        }
    }

    func refreshAccessibilityStatus() {
        accessibilityStatus = permissionService.accessibilityStatus()
        AppLogger.coordination.debug(
            "Accessibility status refreshed to \(self.accessibilityStatus.displayName, privacy: .public)"
        )
    }

    func resetOverlay() {
        refreshAccessibilityStatus()
        launcherViewModel.dismiss()
        AppLogger.coordination.info("Overlay state reset")
    }

    func refreshDiscoveredWindows() {
        refreshAccessibilityStatus()

        if accessibilityStatus == .authorized {
            launcherViewModel.present(
                windows: discoveredWindowRecords(),
                inputText: isLauncherVisible ? launcherState.inputText : "",
                permissionState: accessibilityStatus
            )
        } else {
            launcherViewModel.present(
                windows: [],
                inputText: isLauncherVisible ? launcherState.inputText : "",
                permissionState: accessibilityStatus
            )
        }
    }

    func activateWindow(_ window: WindowRecord) {
        guard let index = launcherViewModel.state.items.firstIndex(where: {
            guard case let .window(result) = $0 else { return false }
            return result.window.id == window.id
        }) else {
            return
        }

        launcherViewModel.selectItem(at: index)
        Task {
            await launcherViewModel.confirmSelection()
        }
    }

    private func showOverlay() {
        refreshAccessibilityStatus()

        let windows = accessibilityStatus == .authorized ? discoveredWindowRecords() : []
        launcherViewModel.present(windows: windows, inputText: "", permissionState: accessibilityStatus)

        if isLauncherVisible {
            NSApp.activate(ignoringOtherApps: true)
        }

        AppLogger.coordination.info(
            "Overlay shown from coordinator with accessibility status \(self.accessibilityStatus.displayName, privacy: .public)"
        )
    }

    private func discoveredWindowRecords() -> [WindowRecord] {
        let activeScreenName = screenService.currentActiveScreen()?.name ?? "unknown"

        do {
            let windows = try windowDiscoveryService.snapshotWindows()
            let records = metadataResolver.resolve(windows)
            AppLogger.coordination.info(
                """
                Overlay invocation snapshot captured on screen \(activeScreenName, privacy: .public) \
                with \(records.count, privacy: .public) candidate windows
                """
            )
            return records
        } catch {
            AppLogger.coordination.error(
                "Overlay invocation snapshot failed on screen \(activeScreenName, privacy: .public): \(String(describing: error), privacy: .public)"
            )

            launcherViewModel.present(
                windows: [],
                inputText: isLauncherVisible ? launcherState.inputText : "",
                permissionState: .authorized
            )
            return []
        }
    }
}
