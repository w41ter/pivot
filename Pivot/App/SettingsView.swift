import AppKit
import SwiftUI
import UniformTypeIdentifiers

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

            Section("Runtime") {
                LabeledContent("Status") {
                    statusBadge(
                        title: appSessionCoordinator.runtimeCoordinator.status.displayName,
                        tint: runtimeStatusTint(appSessionCoordinator.runtimeCoordinator.status)
                    )
                }

                LabeledContent("Script") {
                    Text(appSessionCoordinator.runtimeCoordinator.settings.normalizedScriptFilePath ?? "Not configured")
                        .foregroundStyle(
                            appSessionCoordinator.runtimeCoordinator.settings.normalizedScriptFilePath == nil ? .secondary : .primary
                        )
                }

                Text(runtimeSummary)
                    .foregroundStyle(.secondary)

                Button("Open Runtime") {
                    appSessionCoordinator.openRuntimeWindow(source: .settings)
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

    private func runtimeStatusTint(_ status: RuntimeStatus) -> Color {
        switch status {
        case .disabled, .stopped:
            .secondary
        case .loading:
            .orange
        case .running:
            .green
        case .failed:
            .red
        }
    }

    private var runtimeSummary: String {
        let status = appSessionCoordinator.runtimeCoordinator.status
        switch status {
        case .disabled:
            return "Runtime is disabled. Open the runtime window to enable a script, inspect hotkeys, or reload the current file."
        case .stopped(let scriptFilePath):
            return "Runtime is enabled but not running\(scriptFilePath.map { " for \($0)." } ?? ".")"
        case .loading(let scriptFilePath):
            return "Runtime is loading \(scriptFilePath)."
        case .running(let scriptFilePath):
            return "Runtime is running \(scriptFilePath)."
        case .failed(_, let error):
            return error.message
        }
    }
}

struct RuntimeView: View {
    @ObservedObject var appSessionCoordinator: AppSessionCoordinator
    @ObservedObject private var runtimeCoordinator: RuntimeCoordinator

    init(appSessionCoordinator: AppSessionCoordinator) {
        self.appSessionCoordinator = appSessionCoordinator
        self.runtimeCoordinator = appSessionCoordinator.runtimeCoordinator
    }

    var body: some View {
        Form {
            Section("Runtime Status") {
                LabeledContent("Current State") {
                    statusBadge(
                        title: runtimeCoordinator.status.displayName,
                        tint: statusTint(runtimeCoordinator.status)
                    )
                }

                Text(statusDescription)
                    .foregroundStyle(.secondary)

                if case let .failed(_, error) = runtimeCoordinator.status {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(error.displayName)
                            .font(.headline)
                        Text(error.message)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Configuration") {
                Toggle(
                    "Enable Runtime",
                    isOn: Binding(
                        get: { runtimeCoordinator.settings.isEnabled },
                        set: { isEnabled in
                            updateSettings { settings in
                                settings.isEnabled = isEnabled
                            }
                        }
                    )
                )

                LabeledContent("Script File") {
                    Text(runtimeCoordinator.settings.normalizedScriptFilePath ?? "Not configured")
                        .foregroundStyle(
                            runtimeCoordinator.settings.normalizedScriptFilePath == nil ? .secondary : .primary
                        )
                        .multilineTextAlignment(.trailing)
                }

                TextField(
                    "/Users/name/.switch/runtime.js",
                    text: Binding(
                        get: { runtimeCoordinator.settings.scriptFilePath ?? "" },
                        set: { scriptFilePath in
                            updateSettings { settings in
                                settings.scriptFilePath = scriptFilePath
                            }
                        }
                    )
                )
                .textFieldStyle(.roundedBorder)

                Button("Choose Script…") {
                    chooseScriptFile()
                }

                Toggle(
                    "Auto Reload",
                    isOn: Binding(
                        get: { runtimeCoordinator.settings.autoReload },
                        set: { autoReload in
                            updateSettings { settings in
                                settings.autoReload = autoReload
                            }
                        }
                    )
                )

                Toggle(
                    "Forward Console Logs",
                    isOn: Binding(
                        get: { runtimeCoordinator.settings.showConsoleLogs },
                        set: { showConsoleLogs in
                            updateSettings { settings in
                                settings.showConsoleLogs = showConsoleLogs
                            }
                        }
                    )
                )
            }

            Section("Actions") {
                HStack(spacing: 12) {
                    Button("Reload") {
                        appSessionCoordinator.reloadRuntime()
                    }
                    .disabled(reloadDisabled)

                    Button("Stop") {
                        appSessionCoordinator.stopRuntime()
                    }
                    .disabled(stopDisabled)
                }
            }

            Section("Recent Logs") {
                HStack {
                    Text("Latest JS runtime logs and API errors.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear") {
                        runtimeCoordinator.clearRecentLogs()
                    }
                    .disabled(runtimeCoordinator.recentLogText.isEmpty)
                }

                TextEditor(
                    text: .constant(
                        runtimeCoordinator.recentLogText.isEmpty
                            ? "No recent runtime logs."
                            : runtimeCoordinator.recentLogText
                    )
                )
                .font(.system(.caption, design: .monospaced))
                .frame(minHeight: 180)
                .disabled(true)
            }

            Section("Registered Hotkeys") {
                if runtimeCoordinator.scriptHotkeys.isEmpty {
                    Text("No runtime hotkeys are currently registered.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(runtimeCoordinator.scriptHotkeys) { registration in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(registration.hotkey.displayName)
                                    .font(.headline)
                                Spacer()
                                statusBadge(
                                    title: registration.registrationStatus.displayName,
                                    tint: registration.failureReason == nil ? .green : .red
                                )
                            }

                            if let failureReason = registration.failureReason {
                                Text(failureReason)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .padding(24)
        .frame(width: 600)
    }

    private var statusDescription: String {
        switch runtimeCoordinator.status {
        case .disabled:
            return "Runtime is disabled. Enable it after choosing a script file."
        case .stopped(let scriptFilePath):
            return "Runtime is enabled but currently stopped\(scriptFilePath.map { " for \($0)" } ?? "")."
        case .loading(let scriptFilePath):
            return "Runtime is loading \(scriptFilePath)."
        case .running(let scriptFilePath):
            return "Runtime is running \(scriptFilePath)."
        case .failed(let scriptFilePath, let error):
            if let scriptFilePath {
                return "Runtime failed while loading \(scriptFilePath): \(error.displayName)."
            }
            return "Runtime failed before a script file was loaded: \(error.displayName)."
        }
    }

    private var reloadDisabled: Bool {
        switch runtimeCoordinator.status {
        case .disabled, .loading:
            return true
        case .stopped, .running, .failed:
            return false
        }
    }

    private var stopDisabled: Bool {
        switch runtimeCoordinator.status {
        case .disabled, .stopped:
            return true
        case .loading, .running, .failed:
            return false
        }
    }

    private func updateSettings(_ update: (inout RuntimeSettings) -> Void) {
        var settings = runtimeCoordinator.settings
        update(&settings)
        appSessionCoordinator.updateRuntimeSettings(settings)
    }

    private func chooseScriptFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            UTType(filenameExtension: "js"),
            UTType(filenameExtension: "mjs"),
            UTType(filenameExtension: "cjs"),
            .json,
            .plainText
        ].compactMap { $0 }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        updateSettings { $0.scriptFilePath = url.path }
    }

    private func statusBadge(title: String, tint: Color) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.14), in: Capsule())
            .foregroundStyle(tint)
    }

    private func statusTint(_ status: RuntimeStatus) -> Color {
        switch status {
        case .disabled, .stopped:
            .secondary
        case .loading:
            .orange
        case .running:
            .green
        case .failed:
            .red
        }
    }
}
