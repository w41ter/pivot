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
    @Published private(set) var overlayState: OverlayViewState = .hidden
    @Published private(set) var accessibilityStatus: AccessibilityStatus = .notDetermined

    let overlayViewModel: OverlayViewModel
    var hotkeyDisplayName: String { hotkeyService.hotkey.displayName }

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

        let historyStore = InMemoryUsageHistoryStore()
        self.historyStore = historyStore
        self.overlayViewModel = OverlayViewModel(
            initialPermissionState: permissionService.accessibilityStatus(),
            searchUseCase: SearchUseCase(historyStore: historyStore),
            permissionStatusProvider: { permissionService.accessibilityStatus() },
            permissionRequester: { permissionService.requestAccessibilityPermission() },
            settingsOpener: { settingsOpener() },
            windowActivator: { try windowActivationService.activate(window: $0) },
            activationRecorder: { windowID, queryFingerprint, date in
                historyStore.recordActivation(windowID: windowID, queryFingerprint: queryFingerprint, at: date)
            },
            onDismissRequested: {
                overlayPresenter.hide()
            }
        )

        overlayViewModel.$state
            .sink { [weak self] state in
                guard let self else { return }
                self.overlayState = state
                self.overlayPresenter.update(state: state)
            }
            .store(in: &cancellables)

        self.accessibilityStatus = permissionService.accessibilityStatus()
        self.overlayState = overlayViewModel.state
    }

    func start() {
        guard hasStarted == false else { return }

        hasStarted = true
        hotkeyService.setHandler { [weak self] in
            self?.toggleOverlay()
        }
        hotkeyService.start()
        refreshAccessibilityStatus()
        overlayPresenter.update(state: .hidden)
        overlayState = .hidden

        AppLogger.coordination.notice(
            """
            App coordinator started with accessibility status \
            \(self.accessibilityStatus.displayName, privacy: .public) and hotkey \
            \(self.hotkeyService.hotkey.displayName, privacy: .public)
            """
        )
    }

    func toggleOverlay() {
        if overlayState.isVisible {
            overlayViewModel.dismiss()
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

        guard overlayState.isVisible else { return }

        if accessibilityStatus == .authorized {
            refreshDiscoveredWindows()
        } else {
            overlayViewModel.present(
                windows: [],
                queryText: overlayState.queryText,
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
        overlayViewModel.dismiss()
        AppLogger.coordination.info("Overlay state reset")
    }

    func refreshDiscoveredWindows() {
        refreshAccessibilityStatus()

        if accessibilityStatus == .authorized {
            overlayViewModel.present(
                windows: discoveredWindowRecords(),
                queryText: overlayState.isVisible ? overlayState.queryText : "",
                permissionState: accessibilityStatus
            )
        } else {
            overlayViewModel.present(
                windows: [],
                queryText: overlayState.isVisible ? overlayState.queryText : "",
                permissionState: accessibilityStatus
            )
        }
    }

    func activateWindow(_ window: WindowRecord) {
        guard let index = overlayViewModel.state.results.firstIndex(where: { $0.window.id == window.id }) else {
            return
        }

        overlayViewModel.selectResult(at: index)
        Task {
            await overlayViewModel.confirmSelection()
        }
    }

    private func showOverlay() {
        refreshAccessibilityStatus()

        let windows = accessibilityStatus == .authorized ? discoveredWindowRecords() : []
        overlayViewModel.present(windows: windows, queryText: "", permissionState: accessibilityStatus)

        if overlayState.isVisible {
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

            overlayViewModel.present(
                windows: [],
                queryText: overlayState.isVisible ? overlayState.queryText : "",
                permissionState: .authorized
            )
            return []
        }
    }
}
