import AppKit
import Combine
import Dispatch
import Foundation

@MainActor
protocol AppCoordinating: AnyObject {
    func start()
    func toggleOverlay()
    func openSettingsWindow()
    func openRuntimeWindow()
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
    private let appDiscoveryService: AppDiscovering
    private let metadataResolver: WindowMetadataResolving
    private let windowActivationService: WindowActivating
    private let appActivationService: AppActivating
    private let settingsOpener: @MainActor () -> Void
    private let runtimeOpener: @MainActor () -> Void
    private let historyStore: InMemoryUsageHistoryStore

    private var cancellables: Set<AnyCancellable> = []
    private var hasStarted = false
    private var isRefreshingLauncherWindows = false

    init(
        overlayPresenter: OverlayPresenting,
        permissionService: PermissionChecking,
        hotkeyService: GlobalHotkeyListening,
        screenService: ScreenProviding,
        windowDiscoveryService: WindowDiscovering,
        appDiscoveryService: AppDiscovering,
        metadataResolver: WindowMetadataResolving,
        windowActivationService: WindowActivating,
        appActivationService: AppActivating,
        settingsOpener: @escaping @MainActor () -> Void,
        runtimeOpener: @escaping @MainActor () -> Void
    ) {
        self.overlayPresenter = overlayPresenter
        self.permissionService = permissionService
        self.hotkeyService = hotkeyService
        self.screenService = screenService
        self.windowDiscoveryService = windowDiscoveryService
        self.appDiscoveryService = appDiscoveryService
        self.metadataResolver = metadataResolver
        self.windowActivationService = windowActivationService
        self.appActivationService = appActivationService
        self.settingsOpener = settingsOpener
        self.runtimeOpener = runtimeOpener
        self.sharedAppStatus = SharedAppStatus(
            accessibilityStatus: permissionService.accessibilityStatus(),
            hotkeyRegistrationStatus: hotkeyService.registrationStatus
        )

        let historyStore = InMemoryUsageHistoryStore()
        self.historyStore = historyStore
        var requestSearchRefresh: ((String) -> Void)?

        self.launcherViewModel = LauncherViewModel(
            initialPermissionState: permissionService.accessibilityStatus(),
            initialSharedAppStatus: sharedAppStatus,
            searchUseCase: SearchUseCase(historyStore: historyStore),
            permissionStatusProvider: { permissionService.accessibilityStatus() },
            permissionRequester: { permissionService.requestAccessibilityPermission() },
            settingsOpener: { settingsOpener() },
            runtimeOpener: { runtimeOpener() },
            windowActivator: { try windowActivationService.activate(window: $0) },
            appActivator: { try appActivationService.activate(app: $0) },
            activationRecorder: { windowID, queryFingerprint, date in
                historyStore.recordActivation(windowID: windowID, queryFingerprint: queryFingerprint, at: date)
            },
            onDismissRequested: {
                // overlayPresenter.hide()
            },
            requestSearchRefresh: { inputText in
                requestSearchRefresh?(inputText)
            }
        )

        requestSearchRefresh = { [weak self] inputText in
            self?.refreshLauncherResultsIfNeeded(for: inputText)
        }

        launcherViewModel.$state
            .sink { [weak self] state in
                guard let self else { return }
                self.launcherState = state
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

    func openRuntimeWindow() {
        runtimeOpener()
    }

    func requestAccessibilityPermission() {
        permissionService.requestAccessibilityPermission()
        refreshAccessibilityStatus()

        guard isLauncherVisible else { return }

        if accessibilityStatus == .authorized {
            launcherViewModel.present(
                windows: nil,
                apps: nil,
                inputText: launcherState.inputText,
                permissionState: accessibilityStatus
            )
        } else {
            launcherViewModel.present(
                windows: nil,
                apps: nil,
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
                apps: discoveredAppRecords(),
                inputText: isLauncherVisible ? launcherState.inputText : "",
                permissionState: accessibilityStatus
            )
        } else {
            launcherViewModel.present(
                windows: nil,
                apps: nil,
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

        launcherViewModel.present(windows: nil, apps: nil, inputText: "", permissionState: accessibilityStatus)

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
                windows: nil,
                apps: nil,
                inputText: isLauncherVisible ? launcherState.inputText : "",
                permissionState: .authorized
            )
            return []
        }
    }

    private func discoveredAppRecords() -> [AppRecord] {
        appDiscoveryService.snapshotApps()
    }

    private func refreshLauncherResultsIfNeeded(for inputText: String) {
        AppLogger.coordination.debug(
            """
            Refresh launcher results requested for input=\(inputText, privacy: .public); \
            visible=\(self.isLauncherVisible, privacy: .public), \
            refreshingWindows=\(self.isRefreshingLauncherWindows, privacy: .public)
            """
        )
        if inputText.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(QueryCommand.app.rawValue) {
            refreshLauncherAppsIfNeeded()
            return
        }

        refreshLauncherWindowsIfNeeded()
    }

    private func refreshLauncherWindowsIfNeeded() {
        guard isRefreshingLauncherWindows == false else {
            AppLogger.coordination.debug("Skipping window refresh because one is already in flight")
            return
        }
        refreshAccessibilityStatus()
        guard accessibilityStatus == .authorized else {
            AppLogger.coordination.debug("Skipping window refresh because accessibility is not authorized")
            launcherViewModel.updateWindows(nil)
            return
        }

        isRefreshingLauncherWindows = true

        let windowDiscoveryService = self.windowDiscoveryService
        let metadataResolver = self.metadataResolver
        let activeScreenName = screenService.currentActiveScreen()?.name ?? "unknown"

        AppLogger.coordination.info(
            "Starting lazy window snapshot for input \(self.launcherState.inputText, privacy: .public)"
        )

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result: Result<[WindowRecord], Error>

            do {
                let windows = try windowDiscoveryService.snapshotWindows()
                result = .success(metadataResolver.resolve(windows))
            } catch {
                result = .failure(error)
            }

            Task { @MainActor [weak self] in
                guard let self else { return }

                self.isRefreshingLauncherWindows = false
                AppLogger.coordination.debug(
                    """
                    Lazy window snapshot completed; visible=\(self.isLauncherVisible, privacy: .public), \
                    currentInput=\(self.launcherState.inputText, privacy: .public)
                    """
                )

                guard self.isLauncherVisible else { return }

                switch result {
                case let .success(records):
                    AppLogger.coordination.info(
                        "Lazy window snapshot captured on screen \(activeScreenName, privacy: .public) with \(records.count, privacy: .public) candidate windows"
                    )
                    self.launcherViewModel.updateWindows(records)
                case let .failure(error):
                    AppLogger.coordination.error(
                        "Lazy window snapshot failed on screen \(activeScreenName, privacy: .public): \(String(describing: error), privacy: .public)"
                    )
                    self.launcherViewModel.updateWindows(nil)
                }
            }
        }
    }

    private func refreshLauncherAppsIfNeeded() {
        let records = discoveredAppRecords()
        launcherViewModel.updateApps(records)
    }
}
