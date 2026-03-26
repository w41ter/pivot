import AppKit
import SwiftUI

@main
struct WindowSwitcherApp: App {
    @NSApplicationDelegateAdaptor(WindowSwitcherAppDelegate.self) private var appDelegate
    @StateObject private var appSessionCoordinator: AppSessionCoordinator

    init() {
        let launchConfiguration = AppLaunchConfiguration()
        let settingsStore = UserDefaultsSettingsStore()
        let overlayWindowController = OverlayWindowController()
        let permissionService = AccessibilityPermissionService()
        let hotkeyService = GlobalHotkeyService()
        let screenService = ScreenService()
        let windowDiscoveryService = AXWindowDiscoveryService()
        let metadataResolver = WindowMetadataResolver(screenService: screenService)
        let windowActivationService = AXWindowActivationService()
        let openSettingsWindow: @MainActor () -> Void = {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
        let coordinator = AppCoordinator(
            overlayPresenter: overlayWindowController,
            permissionService: permissionService,
            hotkeyService: hotkeyService,
            screenService: screenService,
            windowDiscoveryService: windowDiscoveryService,
            metadataResolver: metadataResolver,
            windowActivationService: windowActivationService,
            settingsOpener: openSettingsWindow
        )
        let sessionCoordinator = AppSessionCoordinator(
            appCoordinator: coordinator,
            hotkeyService: hotkeyService,
            settingsStore: settingsStore,
            settingsWindowOpener: openSettingsWindow,
            launchConfiguration: launchConfiguration
        )
        _appSessionCoordinator = StateObject(wrappedValue: sessionCoordinator)
        appDelegate.activationPolicy = launchConfiguration.showsDebugWindow ? .regular : .accessory
        appDelegate.debugWindowController = DebugWindowController(
            appCoordinator: sessionCoordinator.appCoordinator,
            statusCoordinator: sessionCoordinator.statusCoordinator
        )
        appDelegate.showsDebugWindowOnLaunch = launchConfiguration.showsDebugWindow
        appDelegate.onDidFinishLaunching = { sessionCoordinator.start() }
        appDelegate.onDidBecomeActive = { sessionCoordinator.retryHotkeyRegistrationIfNeeded() }

        AppLogger.app.notice("Application launch initialized")
    }

    var body: some Scene {
        menuBarScene

        Settings {
            SettingsView(appSessionCoordinator: appSessionCoordinator)
        }
    }

    @SceneBuilder
    private var menuBarScene: some Scene {
        MenuBarExtra(
            "WS",
            systemImage: appSessionCoordinator.statusCoordinator.appStatus.menuBarSymbolName
        ) {
            AppMenuBarContent(appSessionCoordinator: appSessionCoordinator)
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct AppMenuBarContent: View {
    @ObservedObject var appSessionCoordinator: AppSessionCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(appSessionCoordinator.statusCoordinator.appStatus.displayName)
                .font(.headline)

            Text(appSessionCoordinator.statusCoordinator.appStatus.detailMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Divider()

            Button("Settings") {
                appSessionCoordinator.openSettingsWindow()
            }

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .frame(minWidth: 260)
    }
}

final class WindowSwitcherAppDelegate: NSObject, NSApplicationDelegate {
    var activationPolicy: NSApplication.ActivationPolicy = .accessory
    var onDidFinishLaunching: (() -> Void)?
    var onDidBecomeActive: (() -> Void)?
    var debugWindowController: DebugWindowController?
    var showsDebugWindowOnLaunch = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(activationPolicy)
        DispatchQueue.main.async { [onDidFinishLaunching] in
            onDidFinishLaunching?()
        }

        guard showsDebugWindowOnLaunch else { return }
        debugWindowController?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        onDidBecomeActive?()
    }
}

@MainActor
final class DebugWindowController: NSWindowController {
    init(appCoordinator: AppCoordinator, statusCoordinator: StatusCoordinator) {
        let rootView = RootView(appCoordinator: appCoordinator, statusCoordinator: statusCoordinator)
        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Window Switcher Debug"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 720, height: 420))
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
