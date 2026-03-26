import Foundation

@MainActor
protocol AppCoordinating: AnyObject {
    func start()
    func toggleOverlay()
    func requestAccessibilityPermission()
    func refreshAccessibilityStatus()
}

@MainActor
final class AppCoordinator: ObservableObject, AppCoordinating {
    @Published private(set) var overlayState: OverlayViewState = .hidden
    @Published private(set) var accessibilityStatus: AccessibilityStatus = .notDetermined

    private let overlayPresenter: OverlayPresenting
    private let permissionService: PermissionChecking
    private let hotkeyService: GlobalHotkeyListening
    private let screenService: ScreenProviding
    private let windowDiscoveryService: WindowDiscovering
    private var hasStarted = false

    init(
        overlayPresenter: OverlayPresenting,
        permissionService: PermissionChecking,
        hotkeyService: GlobalHotkeyListening,
        screenService: ScreenProviding,
        windowDiscoveryService: WindowDiscovering
    ) {
        self.overlayPresenter = overlayPresenter
        self.permissionService = permissionService
        self.hotkeyService = hotkeyService
        self.screenService = screenService
        self.windowDiscoveryService = windowDiscoveryService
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
        let nextState: OverlayViewState

        if overlayState.isVisible {
            overlayPresenter.hide()
            nextState = .hidden
            AppLogger.coordination.info("Overlay hidden from coordinator")
        } else {
            nextState = nextOverlayStateForInvocation()
            overlayPresenter.update(state: nextState)
            captureDiscoverySnapshotIfPossible()
            AppLogger.coordination.info(
                "Overlay shown from coordinator with accessibility status \(self.accessibilityStatus.displayName, privacy: .public)"
            )
        }

        overlayState = nextState
    }

    func requestAccessibilityPermission() {
        permissionService.requestAccessibilityPermission()
        refreshAccessibilityStatus()

        if overlayState.isVisible {
            let nextState = nextOverlayStateForCurrentStatus()
            overlayPresenter.update(state: nextState)
            overlayState = nextState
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
        overlayPresenter.update(state: .hidden)
        overlayState = .hidden

        AppLogger.coordination.info("Overlay state reset")
    }

    private func nextOverlayStateForInvocation() -> OverlayViewState {
        refreshAccessibilityStatus()

        if accessibilityStatus == .authorized {
            return .placeholderVisible
        }

        if accessibilityStatus == .notDetermined {
            permissionService.requestAccessibilityPermission()
            refreshAccessibilityStatus()
        }

        return nextOverlayStateForCurrentStatus()
    }

    private func nextOverlayStateForCurrentStatus() -> OverlayViewState {
        switch accessibilityStatus {
        case .authorized:
            .placeholderVisible
        case .denied, .notDetermined:
            .permissionRequired(status: accessibilityStatus)
        }
    }

    private func captureDiscoverySnapshotIfPossible() {
        guard accessibilityStatus == .authorized else { return }

        let activeScreenName = screenService.currentActiveScreen()?.name ?? "unknown"

        do {
            let windows = try windowDiscoveryService.snapshotWindows()
            AppLogger.coordination.info(
                """
                Overlay invocation snapshot captured on screen \(activeScreenName, privacy: .public) \
                with \(windows.count, privacy: .public) candidate windows
                """
            )
        } catch {
            AppLogger.coordination.error(
                "Overlay invocation snapshot failed on screen \(activeScreenName, privacy: .public): \(String(describing: error), privacy: .public)"
            )
        }
    }
}
