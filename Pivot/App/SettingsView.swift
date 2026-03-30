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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                overviewCard

                HStack(alignment: .top, spacing: 18) {
                    shortcutCard
                    VStack(alignment: .leading, spacing: 18) {
                        accessibilityCard
                        runtimeCard

                        if appSessionCoordinator.launchConfiguration.showsDebugWindow {
                            developerCard
                        }
                    }
                    .frame(width: 260)
                }
            }
            .padding(24)
        }
        .frame(width: 760)
        .frame(minHeight: 640)
        .background(Color(nsColor: .windowBackgroundColor))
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

    private var overviewCard: some View {
        card {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Switch Settings", systemImage: "switch.2")
                            .font(.title2.weight(.semibold))

                        statusBadge(
                            title: statusCoordinator.appStatus.displayName,
                            tint: appStatusTint(statusCoordinator.appStatus)
                        )

                        Text(settingsCoordinator.settings.hotkey.displayName)
                            .font(.headline)

                        Text(statusCoordinator.appStatus.detailMessage)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .trailing, spacing: 10) {
                        metricTile(title: "Shortcut", value: settingsCoordinator.settings.hotkey.displayName)
                        metricTile(title: "Runtime", value: appSessionCoordinator.runtimeCoordinator.status.displayName)
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        appSessionCoordinator.retryHotkeyRegistrationIfNeeded()
                    } label: {
                        Label("Retry Registration", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        appSessionCoordinator.refreshAccessibilityStatus()
                    } label: {
                        Label("Refresh Access", systemImage: "hand.raised")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        appSessionCoordinator.openRuntimeWindow(source: .settings)
                    } label: {
                        Label("Open Runtime", systemImage: "bolt.horizontal.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private var shortcutCard: some View {
        card(title: "Shortcut", symbol: "command.square") {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Current Shortcut")
                        .font(.headline)

                    Text(settingsCoordinator.settings.hotkey.displayName)
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Key")
                        .font(.headline)

                    Picker("Key", selection: $selectedKey) {
                        ForEach(HotkeyKey.allCases) { key in
                            Text(key.displayName).tag(key)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Modifiers")
                        .font(.headline)

                    HStack(spacing: 10) {
                        modifierToggle(title: "Control", isOn: $includesControl)
                        modifierToggle(title: "Option", isOn: $includesOption)
                    }

                    HStack(spacing: 10) {
                        modifierToggle(title: "Shift", isOn: $includesShift)
                        modifierToggle(title: "Command", isOn: $includesCommand)
                    }
                }

                if composedModifiers.isEmpty {
                    Text("Using at least one modifier is strongly recommended to avoid conflicts.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                settingRow(
                    title: "Registration",
                    detail: statusCoordinator.hotkeyRegistrationStatus.guidanceMessage
                ) {
                    statusBadge(
                        title: statusCoordinator.hotkeyRegistrationStatus.displayName,
                        tint: hotkeyStatusTint(statusCoordinator.hotkeyRegistrationStatus)
                    )
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var accessibilityCard: some View {
        card(title: "Accessibility", symbol: "hand.raised.fill") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    statusBadge(
                        title: statusCoordinator.accessibilityStatus.displayName,
                        tint: accessibilityStatusTint(statusCoordinator.accessibilityStatus)
                    )

                    Spacer()
                }

                Text(statusCoordinator.accessibilityStatus.guidanceMessage)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 10) {
                    Button("Refresh Status") {
                        appSessionCoordinator.refreshAccessibilityStatus()
                    }
                    .buttonStyle(.bordered)

                    Button("Request Permission") {
                        appSessionCoordinator.requestAccessibilityPermission()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var runtimeCard: some View {
        card(title: "Runtime", symbol: "bolt.horizontal.circle") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    statusBadge(
                        title: appSessionCoordinator.runtimeCoordinator.status.displayName,
                        tint: runtimeStatusTint(appSessionCoordinator.runtimeCoordinator.status)
                    )

                    Spacer()
                }

                Text(appSessionCoordinator.runtimeCoordinator.settings.normalizedScriptFilePath ?? "Not configured")
                    .font(.subheadline)
                    .foregroundStyle(
                        appSessionCoordinator.runtimeCoordinator.settings.normalizedScriptFilePath == nil ? .secondary : .primary
                    )
                    .fixedSize(horizontal: false, vertical: true)

                Text(runtimeSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Open Runtime") {
                    appSessionCoordinator.openRuntimeWindow(source: .settings)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var developerCard: some View {
        card(title: "Developer Only", symbol: "ladybug") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Debug launch mode is enabled for this session.")
                    .foregroundStyle(.secondary)

                snapshotRow(title: "Configured Hotkey", value: settingsCoordinator.settings.hotkey.displayName, tint: .primary)
                snapshotRow(title: "Shared Status", value: statusCoordinator.appStatus.displayName, tint: appStatusTint(statusCoordinator.appStatus))
            }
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

    private func modifierToggle(title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.subheadline.weight(.semibold))
        }
        .toggleStyle(.switch)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                .font(.headline)
                .multilineTextAlignment(.trailing)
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

    private func snapshotRow(title: String, value: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
        }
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

    private func appStatusTint(_ status: AppStatus) -> Color {
        switch status {
        case .ready:
            .green
        case .hotkeyInactive:
            .secondary
        case .accessibilityPermissionMissing, .hotkeyUnavailable:
            .orange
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
