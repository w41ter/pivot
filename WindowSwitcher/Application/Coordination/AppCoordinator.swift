import Foundation
import AppKit

@MainActor
protocol AppCoordinating: AnyObject {
    func start()
    func toggleOverlay()
    func requestAccessibilityPermission()
    func refreshAccessibilityStatus()
    func refreshDiscoveredWindows()
    func activateWindow(_ window: WindowRecord)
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
    private let metadataResolver: WindowMetadataResolving
    private let windowActivationService: WindowActivating
    private var hasStarted = false

    init(
        overlayPresenter: OverlayPresenting,
        permissionService: PermissionChecking,
        hotkeyService: GlobalHotkeyListening,
        screenService: ScreenProviding,
        windowDiscoveryService: WindowDiscovering,
        metadataResolver: WindowMetadataResolving,
        windowActivationService: WindowActivating
    ) {
        self.overlayPresenter = overlayPresenter
        self.permissionService = permissionService
        self.hotkeyService = hotkeyService
        self.screenService = screenService
        self.windowDiscoveryService = windowDiscoveryService
        self.metadataResolver = metadataResolver
        self.windowActivationService = windowActivationService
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
            nextState = loadOverlayStateForInvocation()
            overlayPresenter.update(state: nextState)
            if nextState.isVisible {
                NSApp.activate(ignoringOtherApps: true)
            }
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
            let nextState = loadOverlayStateForCurrentStatus()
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

    func refreshDiscoveredWindows() {
        let nextState = loadOverlayStateForCurrentStatus()
        overlayPresenter.update(state: nextState)
        overlayState = nextState
    }

    func activateWindow(_ window: WindowRecord) {
        do {
            try windowActivationService.activate(window: window)
            overlayPresenter.hide()
            overlayState = .hidden
        } catch {
            let nextState = OverlayViewState.discoveredWindows(
                overlayState.windows,
                statusMessage: "Activation failed for \(window.appName): \(String(describing: error))"
            )
            overlayPresenter.update(state: nextState)
            overlayState = nextState
            AppLogger.coordination.error(
                "Window activation failed for \(window.appName, privacy: .public) / \(window.title, privacy: .public): \(String(describing: error), privacy: .public)"
            )
        }
    }

    private func loadOverlayStateForInvocation() -> OverlayViewState {
        refreshAccessibilityStatus()

        if accessibilityStatus == .authorized {
            return discoveredWindowState()
        }

        if accessibilityStatus == .notDetermined {
            permissionService.requestAccessibilityPermission()
            refreshAccessibilityStatus()
        }

        return loadOverlayStateForCurrentStatus()
    }

    private func loadOverlayStateForCurrentStatus() -> OverlayViewState {
        switch accessibilityStatus {
        case .authorized:
            discoveredWindowState()
        case .denied, .notDetermined:
            .permissionRequired(status: accessibilityStatus)
        }
    }

    private func discoveredWindowState() -> OverlayViewState {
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
            let statusMessage = records.isEmpty
                ? "No switchable windows were discovered on this snapshot."
                : "Select a discovered window to activate it."
            return .discoveredWindows(records, statusMessage: statusMessage)
        } catch {
            AppLogger.coordination.error(
                "Overlay invocation snapshot failed on screen \(activeScreenName, privacy: .public): \(String(describing: error), privacy: .public)"
            )
            return .discoveredWindows(
                [],
                statusMessage: "Discovery failed: \(String(describing: error))"
            )
        }
    }
}
