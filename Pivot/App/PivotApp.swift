import AppKit
import SwiftUI

@main
struct PivotApp: App {
    @NSApplicationDelegateAdaptor(PivotAppDelegate.self) private var appDelegate
    @StateObject private var appSessionCoordinator: AppSessionCoordinator
    private let settingsWindowController: SettingsWindowController
    private let runtimeWindowController: RuntimeWindowController

    init() {
        let launchConfiguration = AppLaunchConfiguration()
        let settingsStore = UserDefaultsSettingsStore()
        let overlayWindowController = OverlayWindowController()
        let permissionService = AccessibilityPermissionService()
        let hotkeyRegistry = HotkeyRegistry()
        let hotkeyService = GlobalHotkeyService(registry: hotkeyRegistry)
        let screenService = ScreenService()
        let windowDiscoveryService = AXWindowDiscoveryService()
        let appDiscoveryService = AppDiscoveryService()
        let metadataResolver = WindowMetadataResolver(screenService: screenService)
        let windowActivationService = AXWindowActivationService()
        let appActivationService = AppActivationService()
        let windowMutationService = AXWindowMutationService()
        let settingsCoordinator = SettingsCoordinator(settingsStore: settingsStore)
        let runtimeHost = JavaScriptRuntimeHost(
            hotkeyRegistry: hotkeyRegistry,
            windowModel: windowMutationService
        )
        let runtimeCoordinator = RuntimeCoordinator(
            settings: settingsCoordinator.settings.runtime,
            hotkeyRegistry: hotkeyRegistry,
            runtimeHost: runtimeHost
        )
        var settingsWindowController: SettingsWindowController?
        var runtimeWindowController: RuntimeWindowController?
        let openSettingsWindow: @MainActor () -> Void = {
            settingsWindowController?.showConfiguredWindow()
        }
        let openRuntimeWindow: @MainActor () -> Void = {
            runtimeWindowController?.showConfiguredWindow()
        }
        var routeSettingsWindow: (@MainActor (AppSessionCoordinator.SettingsOpenSource) -> Void)?
        var routeRuntimeWindow: (@MainActor (AppSessionCoordinator.RuntimeOpenSource) -> Void)?
        let coordinator = AppCoordinator(
            overlayPresenter: overlayWindowController,
            permissionService: permissionService,
            hotkeyService: hotkeyService,
            screenService: screenService,
            windowDiscoveryService: windowDiscoveryService,
            appDiscoveryService: appDiscoveryService,
            metadataResolver: metadataResolver,
            windowActivationService: windowActivationService,
            appActivationService: appActivationService,
            settingsOpener: {
                routeSettingsWindow?(.launcherCommand)
            },
            runtimeOpener: {
                routeRuntimeWindow?(.launcherCommand)
            }
        )
        let sessionCoordinator = AppSessionCoordinator(
            appCoordinator: coordinator,
            hotkeyService: hotkeyService,
            settingsCoordinator: settingsCoordinator,
            runtimeCoordinator: runtimeCoordinator,
            settingsWindowOpener: openSettingsWindow,
            runtimeWindowOpener: openRuntimeWindow,
            launchConfiguration: launchConfiguration
        )
        overlayWindowController.bind(viewModel: coordinator.launcherViewModel)
        routeSettingsWindow = { source in
            sessionCoordinator.openSettingsWindow(source: source)
        }
        routeRuntimeWindow = { source in
            sessionCoordinator.openRuntimeWindow(source: source)
        }
        let resolvedSettingsWindowController = SettingsWindowController(appSessionCoordinator: sessionCoordinator)
        let resolvedRuntimeWindowController = RuntimeWindowController(appSessionCoordinator: sessionCoordinator)
        settingsWindowController = resolvedSettingsWindowController
        runtimeWindowController = resolvedRuntimeWindowController
        _appSessionCoordinator = StateObject(wrappedValue: sessionCoordinator)
        self.settingsWindowController = resolvedSettingsWindowController
        self.runtimeWindowController = resolvedRuntimeWindowController
        appDelegate.activationPolicy = launchConfiguration.showsDebugWindow ? .regular : .accessory
        appDelegate.debugWindowController = DebugWindowController(
            appCoordinator: sessionCoordinator.appCoordinator,
            statusCoordinator: sessionCoordinator.statusCoordinator
        )
        appDelegate.showsDebugWindowOnLaunch = launchConfiguration.showsDebugWindow
        appDelegate.onDidFinishLaunching = { sessionCoordinator.start() }
        appDelegate.onDidBecomeActive = { sessionCoordinator.handleApplicationDidBecomeActive() }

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
        MenuBarExtra {
            AppMenuBarContent(appSessionCoordinator: appSessionCoordinator)
        } label: {
            AppMenuBarLabel(statusCoordinator: appSessionCoordinator.statusCoordinator)
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct AppMenuBarLabel: View {
    @ObservedObject var statusCoordinator: StatusCoordinator

    var body: some View {
        Image(systemName: statusCoordinator.appStatus.menuBarSymbolName)
            .help(statusCoordinator.appStatus.menuBarHint)
            .accessibilityLabel("Pivot")
            .accessibilityValue(statusCoordinator.appStatus.displayName)
    }
}

private struct AppMenuBarContent: View {
    @ObservedObject var appSessionCoordinator: AppSessionCoordinator
    @ObservedObject private var statusCoordinator: StatusCoordinator

    init(appSessionCoordinator: AppSessionCoordinator) {
        self.appSessionCoordinator = appSessionCoordinator
        self.statusCoordinator = appSessionCoordinator.statusCoordinator
    }

    var body: some View {
        Group {
            statusSummary

            if appStatus == .accessibilityPermissionMissing {
                permissionActions
            }

            Divider()

            Button("Settings") {
                appSessionCoordinator.openSettingsWindow(source: .menuBar)
            }

            Button("Runtime") {
                appSessionCoordinator.openRuntimeWindow(source: .menuBar)
            }

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .onAppear {
            appSessionCoordinator.refreshAccessibilityStatus()
        }
    }

    private var appStatus: AppStatus {
        statusCoordinator.appStatus
    }

    private var statusSummary: some View {
        Button {
        } label: {
            Label(appStatus.menuBarStatusLine, systemImage: appStatus.menuBarSymbolName)
        }
        .disabled(true)
        .help(appStatus.menuBarHint)
        .frame(minWidth: 220, alignment: .leading)
    }

    private var permissionActions: some View {
        Group {
            Button {
                appSessionCoordinator.requestAccessibilityPermission()
            } label: {
                Label("Grant Access", systemImage: "hand.raised")
            }

            Button {
                appSessionCoordinator.refreshAccessibilityStatus()
            } label: {
                Label("Refresh Access", systemImage: "arrow.clockwise")
            }
        }
    }
}

final class PivotAppDelegate: NSObject, NSApplicationDelegate {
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
        window.title = "Pivot Debug"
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

@MainActor
final class SettingsWindowController: NSWindowController {
    init(appSessionCoordinator: AppSessionCoordinator) {
        let rootView = SettingsView(appSessionCoordinator: appSessionCoordinator)
        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 560, height: 520))
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        self.shouldCascadeWindows = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showConfiguredWindow() {
        guard let window else {
            AppLogger.app.error("Failed to show settings window because the NSWindow instance was unavailable")
            return
        }

        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }
}

@MainActor
final class RuntimeWindowController: NSWindowController {
    init(appSessionCoordinator: AppSessionCoordinator) {
        let rootView = RuntimeView(appSessionCoordinator: appSessionCoordinator)
        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Runtime"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 700, height: 760))
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        self.shouldCascadeWindows = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showConfiguredWindow() {
        guard let window else {
            AppLogger.app.error("Failed to show runtime window because the NSWindow instance was unavailable")
            return
        }

        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
    }
}
