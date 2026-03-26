import AppKit
import SwiftUI

struct CompactLauncherView: View {
    @ObservedObject var viewModel: LauncherViewModel

    @FocusState private var isInputFocused: Bool

    private let rowHeight: CGFloat = 56

    var body: some View {
        VStack(spacing: 10) {
            inputField

            if let message = viewModel.state.unavailableMessage {
                unavailablePanel(message)
            } else if viewModel.state.isDropdownVisible {
                dropdownList
            } else if let message = viewModel.state.inlineStatusMessage {
                inlineMessage(message)
            }

            if let status = sharedStatusMessage {
                sharedStatusBanner(status)
            }
        }
        .padding(18)
        .frame(width: 520)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.16), radius: 30, y: 18)
        .background(
            LauncherKeyboardMonitor(
                isEnabled: isInputFocused && viewModel.state.isVisible,
                onTab: { viewModel.handleTab() }
            )
        )
        .onAppear {
            viewModel.onAppear()
            DispatchQueue.main.async {
                isInputFocused = true
            }
        }
        .onChange(of: viewModel.state.isVisible) { _, isVisible in
            guard isVisible else { return }
            DispatchQueue.main.async {
                isInputFocused = true
            }
        }
        .onMoveCommand { direction in
            switch direction {
            case .up:
                viewModel.moveSelectionUp()
            case .down:
                viewModel.moveSelectionDown()
            default:
                break
            }
        }
        .onExitCommand {
            viewModel.dismiss()
        }
    }

    private var inputField: some View {
        HStack(spacing: 10) {
            Image(systemName: viewModel.state.mode == .commandSuggestions ? "terminal" : "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField("Search windows or type / for commands", text: Binding(
                get: { viewModel.state.inputText },
                set: { viewModel.onInputChanged($0) }
            ))
            .textFieldStyle(.plain)
            .focused($isInputFocused)
            .onSubmit {
                Task {
                    await viewModel.confirmSelection()
                }
            }

            if viewModel.state.isLoading {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.18))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }

    private var dropdownList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(viewModel.state.items.enumerated()), id: \.element.id) { index, item in
                    Button {
                        viewModel.selectItem(at: index)
                        Task {
                            await viewModel.confirmSelection()
                        }
                    } label: {
                        rowView(for: item, isSelected: viewModel.state.selectedIndex == index)
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxHeight: rowHeight * CGFloat(viewModel.state.visibleRowCount))
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func inlineMessage(_ message: LauncherMessage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: iconName(for: message))
                .foregroundStyle(iconColor(for: message))

            Text(message.text)
                .font(.callout)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.1))
        )
    }

    private func unavailablePanel(_ message: LauncherMessage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)

                Text("Launcher Unavailable")
                    .font(.headline)
            }

            Text(message.text)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.orange.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 1)
        )
    }

    private func sharedStatusBanner(_ status: SharedLauncherStatusMessage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: status.symbolName)
                .foregroundStyle(status.tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.state.appStatus.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)

                Text(status.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(status.tint.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(status.tint.opacity(0.22), lineWidth: 1)
        )
    }

    private func rowView(for item: LauncherListItem, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: itemSymbol(for: item))
                .frame(width: 18)
                .foregroundStyle(isSelected ? Color.accentColor : .secondary)

            VStack(alignment: .leading, spacing: 4) {
                switch item {
                case let .command(command):
                    Text(command.command)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(command.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                case let .window(result):
                    HStack(spacing: 8) {
                        Text(result.window.appName)
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text(result.window.screenName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Text(result.window.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .frame(height: rowHeight)
        .background(isSelected ? Color.accentColor.opacity(0.16) : Color.clear)
        .contentShape(Rectangle())
    }

    private func itemSymbol(for item: LauncherListItem) -> String {
        switch item {
        case .command:
            return "chevron.forward"
        case .window:
            return "macwindow"
        }
    }

    private func iconName(for message: LauncherMessage) -> String {
        switch message.kind {
        case .info:
            return "info.circle"
        case .emptyResults:
            return "magnifyingglass"
        case .unavailable:
            return "hand.raised"
        case .error:
            return "exclamationmark.triangle"
        }
    }

    private func iconColor(for message: LauncherMessage) -> Color {
        switch message.kind {
        case .info:
            return .secondary
        case .emptyResults:
            return .secondary
        case .unavailable:
            return .orange
        case .error:
            return .red
        }
    }

    private var borderColor: Color {
        if viewModel.state.mode == .unavailable {
            return Color.orange.opacity(0.35)
        }

        if let message = viewModel.state.message, message.kind == .error {
            return Color.red.opacity(0.35)
        }

        return Color.white.opacity(0.12)
    }

    private var sharedStatusMessage: SharedLauncherStatusMessage? {
        switch viewModel.state.appStatus {
        case .ready, .accessibilityPermissionMissing:
            return nil
        case .hotkeyInactive:
            return SharedLauncherStatusMessage(
                symbolName: "clock.badge.exclamationmark",
                tint: .secondary,
                text: viewModel.state.appStatus.detailMessage
            )
        case .hotkeyUnavailable:
            return SharedLauncherStatusMessage(
                symbolName: "exclamationmark.triangle",
                tint: .orange,
                text: viewModel.state.appStatus.detailMessage
            )
        }
    }
}

private struct SharedLauncherStatusMessage {
    let symbolName: String
    let tint: Color
    let text: String
}

private struct LauncherKeyboardMonitor: NSViewRepresentable {
    let isEnabled: Bool
    let onTab: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTab: onTab)
    }

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView()
        context.coordinator.hostView = view
        context.coordinator.installMonitorIfNeeded()
        return view
    }

    func updateNSView(_ nsView: MonitorView, context: Context) {
        context.coordinator.hostView = nsView
        context.coordinator.isEnabled = isEnabled
        context.coordinator.onTab = onTab
        context.coordinator.installMonitorIfNeeded()
    }

    static func dismantleNSView(_ nsView: MonitorView, coordinator: Coordinator) {
        coordinator.removeMonitor()
    }

    @MainActor
    final class Coordinator {
        weak var hostView: NSView?
        var isEnabled = false
        var onTab: () -> Void

        private var localMonitor: Any?

        init(onTab: @escaping () -> Void) {
            self.onTab = onTab
        }

        func installMonitorIfNeeded() {
            guard localMonitor == nil else { return }

            localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                self?.handle(event) ?? event
            }
        }

        func removeMonitor() {
            guard let localMonitor else { return }
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard isEnabled else { return event }
            guard event.keyCode == 48 else { return event }
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty else { return event }
            guard let hostView, event.window === hostView.window else { return event }

            let firstResponder = hostView.window?.firstResponder
            guard firstResponder is NSTextView else { return event }

            onTab()
            return nil
        }
    }

    final class MonitorView: NSView {}
}
