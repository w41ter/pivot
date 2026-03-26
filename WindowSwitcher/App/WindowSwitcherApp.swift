import SwiftUI

@main
struct WindowSwitcherApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appCoordinator: AppCoordinator

    init() {
        let overlayWindowController = OverlayWindowController()
        let permissionService = AccessibilityPermissionService()
        let hotkeyService = GlobalHotkeyService()
        let screenService = ScreenService()
        let windowDiscoveryService = AXWindowDiscoveryService()
        let metadataResolver = WindowMetadataResolver(screenService: screenService)
        let windowActivationService = AXWindowActivationService()
        let coordinator = AppCoordinator(
            overlayPresenter: overlayWindowController,
            permissionService: permissionService,
            hotkeyService: hotkeyService,
            screenService: screenService,
            windowDiscoveryService: windowDiscoveryService,
            metadataResolver: metadataResolver,
            windowActivationService: windowActivationService
        )
        _appCoordinator = StateObject(wrappedValue: coordinator)

        AppLogger.app.notice("Application launch initialized")
    }

    var body: some Scene {
        WindowGroup("Window Switcher") {
            RootView(appCoordinator: appCoordinator)
        }
        .defaultSize(width: 720, height: 420)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            AppLogger.lifecycle.info("Scene phase changed to \(newPhase.logName, privacy: .public)")

            if newPhase == .active {
                appCoordinator.start()
            }
        }

        Settings {
            SettingsView()
        }
    }
}
