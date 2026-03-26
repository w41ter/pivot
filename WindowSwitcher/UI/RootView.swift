import SwiftUI

struct RootView: View {
    @ObservedObject var appCoordinator: AppCoordinator
    @ObservedObject private var statusCoordinator: StatusCoordinator
    @ObservedObject private var overlayViewModel: OverlayViewModel

    init(appCoordinator: AppCoordinator, statusCoordinator: StatusCoordinator) {
        self.appCoordinator = appCoordinator
        self.statusCoordinator = statusCoordinator
        self.overlayViewModel = appCoordinator.overlayViewModel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Window Switcher")
                .font(.largeTitle.weight(.semibold))

            Text("Milestone 2 search is wired with live filtering, ranked results, and keyboard-first activation.")
                .foregroundStyle(.secondary)

            Text("Global shortcut: `\(appCoordinator.hotkeyDisplayName)`")
                .font(.headline)

            GroupBox("Current State") {
                VStack(alignment: .leading, spacing: 10) {
                    LabeledContent("Overlay") {
                        Text(appCoordinator.overlayState.isVisible ? "Visible" : "Hidden")
                    }

                    LabeledContent("Accessibility") {
                        Text(appCoordinator.accessibilityStatus.displayName)
                    }

                    LabeledContent("Shared Status") {
                        Text(statusCoordinator.appStatus.displayName)
                    }

                    LabeledContent("Hotkey") {
                        Text(statusCoordinator.hotkeyRegistrationStatus.displayName)
                    }

                    LabeledContent("Status") {
                        Text(appCoordinator.overlayState.statusMessage)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if appCoordinator.overlayState.isVisible {
                PlaceholderOverlayView(
                    viewModel: overlayViewModel,
                    onRefreshSnapshot: appCoordinator.refreshDiscoveredWindows,
                    onOpenSettings: appCoordinator.openSettingsWindow,
                    onRequestAccessibilityPermission: appCoordinator.requestAccessibilityPermission,
                    onRefreshAccessibilityStatus: appCoordinator.refreshAccessibilityStatus
                )
            } else {
                ContentUnavailableView(
                    "Overlay Hidden",
                    systemImage: "rectangle.slash",
                    description: Text("Press Option+Space or use the controls below to open the searchable overlay.")
                )
                .frame(maxWidth: .infinity)
                .frame(minHeight: 220)
            }

            HStack(spacing: 12) {
                Button("Toggle Overlay") {
                    appCoordinator.toggleOverlay()
                }
                .keyboardShortcut(.space, modifiers: [.option])

                Button("Refresh Permission") {
                    appCoordinator.refreshAccessibilityStatus()
                }
                .buttonStyle(.bordered)

                Button("Refresh Windows") {
                    appCoordinator.refreshDiscoveredWindows()
                }
                .buttonStyle(.bordered)

                Button("Request Permission") {
                    appCoordinator.requestAccessibilityPermission()
                }
                .buttonStyle(.bordered)

                Button("Reset State") {
                    appCoordinator.resetOverlay()
                }
                .buttonStyle(.bordered)
            }

            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
