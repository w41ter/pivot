import SwiftUI

struct RootView: View {
    @ObservedObject var appCoordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Window Switcher")
                .font(.largeTitle.weight(.semibold))

            Text("Milestone 1 foundation now includes discovery, metadata normalization, and direct activation of discovered windows.")
                .foregroundStyle(.secondary)

            Text("Global shortcut: `Option+Space`")
                .font(.headline)

            GroupBox("Current State") {
                VStack(alignment: .leading, spacing: 10) {
                    LabeledContent("Overlay") {
                        Text(appCoordinator.overlayState.isVisible ? "Visible" : "Hidden")
                    }

                    LabeledContent("Accessibility") {
                        Text(appCoordinator.accessibilityStatus.displayName)
                    }

                    LabeledContent("Status") {
                        Text(appCoordinator.overlayState.statusMessage)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            PlaceholderOverlayView(
                state: appCoordinator.overlayState,
                onRequestAccessibilityPermission: appCoordinator.requestAccessibilityPermission,
                onRefreshSnapshot: appCoordinator.refreshDiscoveredWindows,
                onActivateWindow: appCoordinator.activateWindow
            )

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
