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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                runtimeHeroCard

                HStack(alignment: .top, spacing: 18) {
                    configurationCard
                    controlRail
                }

                logsCard
                hotkeysCard
            }
            .padding(24)
        }
        .frame(width: 760)
        .frame(minHeight: 680)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var runtimeHeroCard: some View {
        card {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Runtime", systemImage: "bolt.horizontal.circle.fill")
                            .font(.title2.weight(.semibold))

                        statusBadge(
                            title: runtimeCoordinator.status.displayName,
                            tint: statusTint(runtimeCoordinator.status)
                        )

                        Text(primaryScriptLabel)
                            .font(.headline)
                            .textSelection(.enabled)

                        Text(statusDescription)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .trailing, spacing: 10) {
                        metricTile(title: "Hotkeys", value: "\(runtimeCoordinator.scriptHotkeys.count)")
                        metricTile(title: "Console", value: runtimeCoordinator.settings.showConsoleLogs ? "On" : "Off")
                    }
                }

                if case let .failed(_, error) = runtimeCoordinator.status {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(error.displayName)
                                .font(.headline)
                            Text(error.message)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                HStack(spacing: 10) {
                    Button {
                        appSessionCoordinator.reloadRuntime()
                    } label: {
                        Label("Reload", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(reloadDisabled)

                    Button {
                        appSessionCoordinator.stopRuntime()
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(stopDisabled)

                    Button {
                        chooseScriptFile()
                    } label: {
                        Label("Choose Script", systemImage: "folder")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                Text(actionHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var configurationCard: some View {
        card(title: "Configuration", symbol: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 16) {
                settingRow(
                    title: "Enable Runtime",
                    detail: "Turns the JavaScript runtime on for the selected script."
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { runtimeCoordinator.settings.isEnabled },
                            set: { isEnabled in
                                updateSettings { settings in
                                    settings.isEnabled = isEnabled
                                }
                            }
                        )
                    )
                    .labelsHidden()
                }

                settingRow(
                    title: "Auto Reload",
                    detail: "Reload the runtime automatically when the script file changes."
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { runtimeCoordinator.settings.autoReload },
                            set: { autoReload in
                                updateSettings { settings in
                                    settings.autoReload = autoReload
                                }
                            }
                        )
                    )
                    .labelsHidden()
                }

                settingRow(
                    title: "Forward Console Logs",
                    detail: "Mirror JavaScript console output into the runtime log panel."
                ) {
                    Toggle(
                        "",
                        isOn: Binding(
                            get: { runtimeCoordinator.settings.showConsoleLogs },
                            set: { showConsoleLogs in
                                updateSettings { settings in
                                    settings.showConsoleLogs = showConsoleLogs
                                }
                            }
                        )
                    )
                    .labelsHidden()
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Script")
                        .font(.headline)

                    Text(currentScriptPath)
                        .font(.subheadline)
                        .foregroundStyle(runtimeCoordinator.settings.normalizedScriptFilePath == nil ? .secondary : .primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(nsColor: .textBackgroundColor))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )

                    HStack(spacing: 10) {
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

                        Button("Choose…") {
                            chooseScriptFile()
                        }
                        .buttonStyle(.bordered)
                    }

                    Text("Absolute paths work best here. Use Choose if you want Finder validation before updating the setting.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var controlRail: some View {
        VStack(alignment: .leading, spacing: 18) {
            card(title: "Controls", symbol: "play.circle") {
                VStack(alignment: .leading, spacing: 12) {
                    controlButton(
                        title: "Reload Runtime",
                        subtitle: reloadDisabled ? "Unavailable while disabled or loading." : "Restart the runtime using the current script.",
                        systemImage: "arrow.clockwise",
                        prominence: .primary,
                        disabled: reloadDisabled,
                        action: appSessionCoordinator.reloadRuntime
                    )

                    controlButton(
                        title: "Stop Runtime",
                        subtitle: stopDisabled ? "Nothing active to stop right now." : "Stop the current runtime process and unregister script hotkeys.",
                        systemImage: "stop.fill",
                        prominence: .secondary,
                        disabled: stopDisabled,
                        action: appSessionCoordinator.stopRuntime
                    )
                }
            }

            card(title: "Snapshot", symbol: "waveform.path.ecg") {
                VStack(alignment: .leading, spacing: 12) {
                    snapshotRow(title: "State", value: runtimeCoordinator.status.displayName, tint: statusTint(runtimeCoordinator.status))
                    snapshotRow(title: "Auto Reload", value: runtimeCoordinator.settings.autoReload ? "Enabled" : "Off", tint: runtimeCoordinator.settings.autoReload ? .green : .secondary)
                    snapshotRow(title: "Logs", value: runtimeCoordinator.settings.showConsoleLogs ? "Forwarding" : "Muted", tint: runtimeCoordinator.settings.showConsoleLogs ? .green : .secondary)
                }
            }
        }
        .frame(width: 240)
    }

    private var logsCard: some View {
        card(title: "Recent Logs", symbol: "terminal") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Text("Latest JS runtime logs and API errors.")
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button("Clear") {
                        runtimeCoordinator.clearRecentLogs()
                    }
                    .buttonStyle(.bordered)
                    .disabled(runtimeCoordinator.recentLogText.isEmpty)
                }

                ScrollView {
                    Text(logText)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(runtimeCoordinator.recentLogText.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(14)
                }
                .frame(minHeight: 220)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
    }

    private var hotkeysCard: some View {
        card(title: "Registered Hotkeys", symbol: "command") {
            VStack(alignment: .leading, spacing: 12) {
                if runtimeCoordinator.scriptHotkeys.isEmpty {
                    Text("No runtime hotkeys are currently registered.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    ForEach(runtimeCoordinator.scriptHotkeys) { registration in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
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
                                    .fixedSize(horizontal: false, vertical: true)
                            } else {
                                Text("Registered and available to the active runtime script.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(hotkeyCardBackground(for: registration.failureReason))
                    }
                }
            }
        }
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

    private var primaryScriptLabel: String {
        runtimeCoordinator.settings.normalizedScriptFilePath ?? "No script selected"
    }

    private var currentScriptPath: String {
        runtimeCoordinator.settings.normalizedScriptFilePath ?? "Choose a JavaScript file to activate the runtime."
    }

    private var logText: String {
        runtimeCoordinator.recentLogText.isEmpty
            ? "No recent runtime logs."
            : runtimeCoordinator.recentLogText
    }

    private var actionHint: String {
        switch runtimeCoordinator.status {
        case .disabled:
            return "Choose a script and enable the runtime to start registering hotkeys."
        case .stopped:
            return "Reload starts the current script again without leaving this window."
        case .loading:
            return "The runtime is currently loading. Wait for registration to finish before reloading again."
        case .running:
            return "The runtime is active. Reload applies script changes, and Stop unregisters runtime-owned hotkeys."
        case .failed:
            return "Review the error details and recent logs, then reload after correcting the script or configuration."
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

    private func card<Content: View>(title: String? = nil, symbol: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                HStack(spacing: 8) {
                    if let symbol {
                        Image(systemName: symbol)
                            .foregroundStyle(.secondary)
                    }

                    Text(title)
                        .font(.headline)
                }
            }

            content()
        }
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func metricTile(title: String, value: String) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(value)
                .font(.title3.weight(.semibold))
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func settingRow<Accessory: View>(title: String, detail: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            accessory()
        }
        .padding(12)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private enum ControlButtonProminence {
        case primary
        case secondary
    }

    private func controlButton(
        title: String,
        subtitle: String,
        systemImage: String,
        prominence: ControlButtonProminence,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if prominence == .primary {
                    Button(action: action) {
                        Label(title, systemImage: systemImage)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(disabled)
                } else {
                    Button(action: action) {
                        Label(title, systemImage: systemImage)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(disabled)
                }
            }

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func snapshotRow(title: String, value: String, tint: Color) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
        }
    }

    private func hotkeyCardBackground(for failureReason: String?) -> some ShapeStyle {
        if failureReason == nil {
            return AnyShapeStyle(Color.green.opacity(0.08))
        }

        return AnyShapeStyle(Color.red.opacity(0.08))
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
