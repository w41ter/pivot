import SwiftUI

struct SettingsView: View {
    @ObservedObject var appSessionCoordinator: AppSessionCoordinator
    @ObservedObject private var statusCoordinator: StatusCoordinator

    init(appSessionCoordinator: AppSessionCoordinator) {
        self.appSessionCoordinator = appSessionCoordinator
        self.statusCoordinator = appSessionCoordinator.statusCoordinator
    }

    var body: some View {
        Form {
            Section("App Status") {
                LabeledContent("Current Status") {
                    Text(statusCoordinator.appStatus.displayName)
                }

                Text(statusCoordinator.appStatus.detailMessage)
                    .foregroundStyle(.secondary)
            }

            Section("Accessibility") {
                LabeledContent("Permission") {
                    Text(statusCoordinator.accessibilityStatus.displayName)
                }

                Text(statusCoordinator.accessibilityStatus.guidanceMessage)
                    .foregroundStyle(.secondary)

                HStack {
                    Button("Refresh Status") {
                        appSessionCoordinator.refreshAccessibilityStatus()
                    }

                    Button("Request Permission") {
                        appSessionCoordinator.requestAccessibilityPermission()
                    }
                }
            }

            Section("Hotkey") {
                LabeledContent("Current Shortcut") {
                    Text("Option+Space")
                }

                LabeledContent("Registration") {
                    Text(statusCoordinator.hotkeyRegistrationStatus.displayName)
                }

                Text(statusCoordinator.hotkeyRegistrationStatus.guidanceMessage)
                    .foregroundStyle(.secondary)
            }

            if appSessionCoordinator.launchConfiguration.showsDebugWindow {
                Section("Developer") {
                    Text("Debug window mode is enabled for this launch.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(24)
        .frame(width: 460)
    }
}
