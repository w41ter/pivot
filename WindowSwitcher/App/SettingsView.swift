import SwiftUI

struct SettingsView: View {
    @ObservedObject var appSessionCoordinator: AppSessionCoordinator
    @ObservedObject private var statusCoordinator: StatusCoordinator
    @ObservedObject private var settingsCoordinator: SettingsCoordinator

    @State private var selectedKey: HotkeyKey
    @State private var includesControl: Bool
    @State private var includesOption: Bool
    @State private var includesShift: Bool
    @State private var includesCommand: Bool

    init(appSessionCoordinator: AppSessionCoordinator) {
        self.appSessionCoordinator = appSessionCoordinator
        self.statusCoordinator = appSessionCoordinator.statusCoordinator
        self.settingsCoordinator = appSessionCoordinator.settingsCoordinator

        let hotkey = appSessionCoordinator.settingsCoordinator.settings.hotkey
        _selectedKey = State(initialValue: hotkey.key)
        _includesControl = State(initialValue: hotkey.modifiers.contains(.control))
        _includesOption = State(initialValue: hotkey.modifiers.contains(.option))
        _includesShift = State(initialValue: hotkey.modifiers.contains(.shift))
        _includesCommand = State(initialValue: hotkey.modifiers.contains(.command))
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

            Section("Shortcut") {
                LabeledContent("Current Shortcut") {
                    Text(settingsCoordinator.settings.hotkey.displayName)
                }

                Picker("Key", selection: $selectedKey) {
                    ForEach(HotkeyKey.allCases) { key in
                        Text(key.displayName).tag(key)
                    }
                }

                Toggle("Control", isOn: $includesControl)
                Toggle("Option", isOn: $includesOption)
                Toggle("Shift", isOn: $includesShift)
                Toggle("Command", isOn: $includesCommand)

                if composedModifiers.isEmpty {
                    Text("Using at least one modifier is strongly recommended to avoid conflicts.")
                        .foregroundStyle(.orange)
                }

                LabeledContent("Registration") {
                    statusBadge(
                        title: statusCoordinator.hotkeyRegistrationStatus.displayName,
                        tint: hotkeyStatusTint(statusCoordinator.hotkeyRegistrationStatus)
                    )
                }

                Text(statusCoordinator.hotkeyRegistrationStatus.guidanceMessage)
                    .foregroundStyle(.secondary)

                Button("Retry Registration") {
                    appSessionCoordinator.retryHotkeyRegistrationIfNeeded()
                }
            }

            Section("Accessibility") {
                LabeledContent("Permission") {
                    statusBadge(
                        title: statusCoordinator.accessibilityStatus.displayName,
                        tint: accessibilityStatusTint(statusCoordinator.accessibilityStatus)
                    )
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

            if appSessionCoordinator.launchConfiguration.showsDebugWindow {
                Section("Developer Only") {
                    Label("Debug launch mode is enabled for this session.", systemImage: "ladybug")
                        .foregroundStyle(.secondary)

                    LabeledContent("Configured Hotkey") {
                        Text(settingsCoordinator.settings.hotkey.displayName)
                    }

                    LabeledContent("Shared Status") {
                        Text(statusCoordinator.appStatus.displayName)
                    }
                }
            }
        }
        .padding(24)
        .frame(width: 520)
        .onChange(of: selectedKey) { _, _ in
            applyHotkeyChange()
        }
        .onChange(of: includesControl) { _, _ in
            applyHotkeyChange()
        }
        .onChange(of: includesOption) { _, _ in
            applyHotkeyChange()
        }
        .onChange(of: includesShift) { _, _ in
            applyHotkeyChange()
        }
        .onChange(of: includesCommand) { _, _ in
            applyHotkeyChange()
        }
        .onReceive(settingsCoordinator.$settings) { settings in
            syncEditorState(with: settings.hotkey)
        }
    }

    private var composedModifiers: HotkeyModifiers {
        var modifiers: HotkeyModifiers = []

        if includesControl {
            modifiers.insert(.control)
        }

        if includesOption {
            modifiers.insert(.option)
        }

        if includesShift {
            modifiers.insert(.shift)
        }

        if includesCommand {
            modifiers.insert(.command)
        }

        return modifiers
    }

    private func applyHotkeyChange() {
        appSessionCoordinator.updateHotkey(
            GlobalHotkey(
                key: selectedKey,
                modifiers: composedModifiers
            )
        )
    }

    private func syncEditorState(with hotkey: GlobalHotkey) {
        selectedKey = hotkey.key
        includesControl = hotkey.modifiers.contains(.control)
        includesOption = hotkey.modifiers.contains(.option)
        includesShift = hotkey.modifiers.contains(.shift)
        includesCommand = hotkey.modifiers.contains(.command)
    }

    private func statusBadge(title: String, tint: Color) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.14), in: Capsule())
            .foregroundStyle(tint)
    }

    private func hotkeyStatusTint(_ status: GlobalHotkeyRegistrationStatus) -> Color {
        switch status {
        case .registered:
            .green
        case .inactive:
            .secondary
        case .unavailable:
            .orange
        }
    }

    private func accessibilityStatusTint(_ status: AccessibilityStatus) -> Color {
        switch status {
        case .authorized:
            .green
        case .notDetermined:
            .orange
        case .denied:
            .red
        }
    }
}
