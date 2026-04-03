import AppKit
import SwiftUI

private enum CompactLauncherStyle {
    static let panelSpacing: CGFloat = 10
    static let panelPadding: CGFloat = 18
    static let rowHeight: CGFloat = 56
    static let panelWidth: CGFloat = 540
    static let panelCornerRadius: CGFloat = 18
    static let panelBorderOpacity = 0.08
    static let panelBorderLineWidth: CGFloat = 0.75
    static let panelShadowOpacity = 0.12
    static let panelShadowRadius: CGFloat = 22
    static let panelShadowYOffset: CGFloat = 14

    static let inputSpacing: CGFloat = 12
    static let inputIconContainerSize: CGFloat = 32
    static let inputIconCornerRadius: CGFloat = 8
    static let inputIconOpacity = 0.07
    static let inputIconSize: CGFloat = 14
    static let inputFontSize: CGFloat = 18
    static let inputHorizontalPadding: CGFloat = 16
    static let inputVerticalPadding: CGFloat = 12
    static let inputBackgroundOpacity = 0.10
    static let inputCornerRadius: CGFloat = 12
    static let inputBorderLineWidth: CGFloat = 1
    static let loadingIndicatorControlSize: ControlSize = .small

    static let dropdownSpacing: CGFloat = 8
    static let dropdownPadding: CGFloat = 8
    static let dropdownBackgroundOpacity = 0.06
    static let dropdownCornerRadius: CGFloat = 12
    static let dropdownBorderOpacity = 0.05
    static let dropdownBorderLineWidth: CGFloat = 0.75
    static let dropdownHeightPadding: CGFloat = 16

    static let messageSpacing: CGFloat = 10
    static let messageHorizontalPadding: CGFloat = 14
    static let messageVerticalPadding: CGFloat = 12
    static let messageBackgroundOpacity = 0.03
    static let messageCornerRadius: CGFloat = 12
    static let messageBorderOpacity = 0.05
    static let messageBorderLineWidth: CGFloat = 0.75

    static let unavailableSpacing: CGFloat = 8
    static let unavailableHorizontalSpacing: CGFloat = 10
    static let unavailablePadding: CGFloat = 14
    static let unavailableBackgroundOpacity = 0.12
    static let unavailableBorderOpacity = 0.28
    static let unavailableBorderLineWidth: CGFloat = 1

    static let statusSpacing: CGFloat = 10
    static let statusTextSpacing: CGFloat = 2
    static let statusHorizontalPadding: CGFloat = 14
    static let statusVerticalPadding: CGFloat = 10
    static let statusBackgroundOpacity = 0.08
    static let statusBorderOpacity = 0.18
    static let statusBorderLineWidth: CGFloat = 1

    static let rowSpacing: CGFloat = 12
    static let rowIndicatorWidth: CGFloat = 3
    static let rowIndicatorHeight: CGFloat = 32
    static let rowIndicatorSelectedOpacity = 0.82
    static let rowIconSize: CGFloat = 32
    static let rowIconCornerRadius: CGFloat = 8
    static let rowIconSelectedBackgroundOpacity = 0.10
    static let rowIconBackgroundOpacity = 0.04
    static let rowSymbolSize: CGFloat = 14
    static let rowTextSpacing: CGFloat = 3
    static let rowDetailSpacing: CGFloat = 6
    static let rowDividerOpacity = 0.35
    static let rowDividerSize: CGFloat = 3
    static let rowBadgeHorizontalPadding: CGFloat = 5
    static let rowBadgeVerticalPadding: CGFloat = 2
    static let rowBadgeBackgroundOpacity = 0.05
    static let rowHorizontalPadding: CGFloat = 12
    static let rowVerticalPadding: CGFloat = 8
    static let rowCornerRadius: CGFloat = 12
    static let rowBorderLineWidth: CGFloat = 1
    static let rowHoverScale: CGFloat = 0.996
    static let rowSelectionAnimationDuration = 0.12
    static let rowHoverAnimationDuration = 0.10

    static let inputBorderWarningOpacity = 0.35
    static let inputBorderDefaultOpacity = 0.10
    static let rowSelectedBackgroundOpacity = 0.10
    static let rowHoverBackgroundOpacity = 0.04
    static let rowDefaultBackgroundOpacity = 0.016
    static let rowSelectedBorderOpacity = 0.18
    static let rowHoverBorderOpacity = 0.08
    static let rowDefaultBorderOpacity = 0.045

    static let minimumSearchTermLength = 2
    static let highlightBackgroundOpacity = 0.12
    static let highlightFontSize = NSFont.systemFontSize
    static let scrollAnimationDuration = 0.14
}

struct CompactLauncherView: View {
    @ObservedObject var viewModel: LauncherViewModel
    var onMeasuredSizeChange: ((CGSize) -> Void)? = nil

    @State private var hoveredItemID: String?

    var body: some View {
        VStack(spacing: CompactLauncherStyle.panelSpacing) {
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
        .padding(CompactLauncherStyle.panelPadding)
        .frame(width: CompactLauncherStyle.panelWidth)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: CompactLauncherStyle.panelCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.panelCornerRadius, style: .continuous)
                .strokeBorder(
                    Color.white.opacity(CompactLauncherStyle.panelBorderOpacity),
                    lineWidth: CompactLauncherStyle.panelBorderLineWidth
                )
        )
        .shadow(
            color: .black.opacity(CompactLauncherStyle.panelShadowOpacity),
            radius: CompactLauncherStyle.panelShadowRadius,
            y: CompactLauncherStyle.panelShadowYOffset
        )
        .background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: CompactLauncherMeasuredSizePreferenceKey.self,
                    value: proxy.size
                )
            }
        )
        .onPreferenceChange(CompactLauncherMeasuredSizePreferenceKey.self) { size in
            guard let onMeasuredSizeChange else { return }
            AppLogger.ui.debug(
                "Compact launcher measured content size \(Int(size.width), privacy: .public)x\(Int(size.height), privacy: .public)"
            )
            onMeasuredSizeChange(size)
        }
        .onAppear {
            viewModel.onAppear()
        }
        .onChange(of: viewModel.state) { newState in
            AppLogger.ui.debug(
                """
                Compact launcher observed state change: \
                mode=\(String(describing: newState.mode), privacy: .public), \
                items=\(newState.items.count, privacy: .public), \
                selected=\(newState.selectedIndex ?? -1, privacy: .public), \
                dropdownVisible=\(newState.isDropdownVisible, privacy: .public), \
                message=\(newState.message?.text ?? "none", privacy: .public), \
                isLoading=\(newState.isLoading, privacy: .public)
                """
            )
        }
        .onExitCommand {
            viewModel.dismiss()
        }
    }

    private var inputField: some View {
        HStack(spacing: CompactLauncherStyle.inputSpacing) {
            ZStack {
                RoundedRectangle(cornerRadius: CompactLauncherStyle.inputIconCornerRadius, style: .continuous)
                    .fill(Color.white.opacity(CompactLauncherStyle.inputIconOpacity))
                    .frame(
                        width: CompactLauncherStyle.inputIconContainerSize,
                        height: CompactLauncherStyle.inputIconContainerSize
                    )

                Image(systemName: viewModel.state.mode == .commandSuggestions ? "terminal" : "magnifyingglass")
                    .font(.system(size: CompactLauncherStyle.inputIconSize, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            LauncherInputField(
                text: Binding(
                    get: { viewModel.inputText },
                    set: { viewModel.onInputChanged($0) }
                ),
                placeholder: "Type / for commands, /win for windows, or /app for apps",
                isFocused: viewModel.isVisible,
                font: .systemFont(ofSize: CompactLauncherStyle.inputFontSize, weight: .medium),
                onSubmit: {
                    Task {
                        await viewModel.confirmSelection()
                    }
                },
                onTab: {
                    viewModel.handleTab()
                },
                onMoveUp: {
                    viewModel.moveSelectionUp()
                },
                onMoveDown: {
                    viewModel.moveSelectionDown()
                }
            )
            .frame(maxWidth: .infinity)

            if viewModel.state.isLoading {
                ProgressView()
                    .controlSize(CompactLauncherStyle.loadingIndicatorControlSize)
            }
        }
        .padding(.horizontal, CompactLauncherStyle.inputHorizontalPadding)
        .padding(.vertical, CompactLauncherStyle.inputVerticalPadding)
        .background(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.inputCornerRadius, style: .continuous)
                .fill(Color.black.opacity(CompactLauncherStyle.inputBackgroundOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.inputCornerRadius, style: .continuous)
                .strokeBorder(borderColor, lineWidth: CompactLauncherStyle.inputBorderLineWidth)
        )
    }

    private var dropdownList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: CompactLauncherStyle.dropdownSpacing) {
                    ForEach(Array(viewModel.state.items.enumerated()), id: \.element.id) { index, item in
                        Button {
                            viewModel.selectItem(at: index)
                            Task {
                                await viewModel.confirmSelection()
                            }
                        } label: {
                            rowView(
                                for: item,
                                isSelected: viewModel.state.selectedIndex == index,
                                isHovered: hoveredItemID == item.id
                            )
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .id(item.id)
                        .onHover { isHovered in
                            hoveredItemID = isHovered ? item.id : (hoveredItemID == item.id ? nil : hoveredItemID)
                        }
                    }
                }
                .padding(CompactLauncherStyle.dropdownPadding)
            }
            .onAppear {
                scrollSelectionIfNeeded(with: proxy)
            }
            .onChange(of: viewModel.state.selectedIndex) { _ in
                scrollSelectionIfNeeded(with: proxy)
            }
        }
        .frame(height: dropdownHeight)
        .background(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.dropdownCornerRadius, style: .continuous)
                .fill(Color.black.opacity(CompactLauncherStyle.dropdownBackgroundOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.dropdownCornerRadius, style: .continuous)
                .strokeBorder(
                    Color.white.opacity(CompactLauncherStyle.dropdownBorderOpacity),
                    lineWidth: CompactLauncherStyle.dropdownBorderLineWidth
                )
        )
        .animation(.easeOut(duration: CompactLauncherStyle.scrollAnimationDuration), value: viewModel.state.visibleRowCount)
    }

    private var dropdownHeight: CGFloat {
        CompactLauncherStyle.rowHeight * CGFloat(viewModel.state.visibleRowCount)
            + CompactLauncherStyle.dropdownHeightPadding
    }

    private func inlineMessage(_ message: LauncherMessage) -> some View {
        HStack(spacing: CompactLauncherStyle.messageSpacing) {
            Image(systemName: iconName(for: message))
                .foregroundStyle(iconColor(for: message))

            Text(message.text)
                .font(.callout)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(.horizontal, CompactLauncherStyle.messageHorizontalPadding)
        .padding(.vertical, CompactLauncherStyle.messageVerticalPadding)
        .background(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.messageCornerRadius, style: .continuous)
                .fill(Color.white.opacity(CompactLauncherStyle.messageBackgroundOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.messageCornerRadius, style: .continuous)
                .strokeBorder(
                    Color.white.opacity(CompactLauncherStyle.messageBorderOpacity),
                    lineWidth: CompactLauncherStyle.messageBorderLineWidth
                )
        )
    }

    private func unavailablePanel(_ message: LauncherMessage) -> some View {
        VStack(alignment: .leading, spacing: CompactLauncherStyle.unavailableSpacing) {
            HStack(spacing: CompactLauncherStyle.unavailableHorizontalSpacing) {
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
        .padding(CompactLauncherStyle.unavailablePadding)
        .background(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.messageCornerRadius, style: .continuous)
                .fill(Color.orange.opacity(CompactLauncherStyle.unavailableBackgroundOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.messageCornerRadius, style: .continuous)
                .strokeBorder(
                    Color.orange.opacity(CompactLauncherStyle.unavailableBorderOpacity),
                    lineWidth: CompactLauncherStyle.unavailableBorderLineWidth
                )
        )
    }

    private func sharedStatusBanner(_ status: SharedLauncherStatusMessage) -> some View {
        HStack(spacing: CompactLauncherStyle.statusSpacing) {
            Image(systemName: status.symbolName)
                .foregroundStyle(status.tint)

            VStack(alignment: .leading, spacing: CompactLauncherStyle.statusTextSpacing) {
                Text(viewModel.state.appStatus.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)

                Text(status.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, CompactLauncherStyle.statusHorizontalPadding)
        .padding(.vertical, CompactLauncherStyle.statusVerticalPadding)
        .background(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.messageCornerRadius, style: .continuous)
                .fill(status.tint.opacity(CompactLauncherStyle.statusBackgroundOpacity))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.messageCornerRadius, style: .continuous)
                .strokeBorder(
                    status.tint.opacity(CompactLauncherStyle.statusBorderOpacity),
                    lineWidth: CompactLauncherStyle.statusBorderLineWidth
                )
        )
    }

    private func rowView(for item: LauncherListItem, isSelected: Bool, isHovered: Bool) -> some View {
        HStack(spacing: CompactLauncherStyle.rowSpacing) {
            Capsule()
                .fill(Color.accentColor.opacity(isSelected ? CompactLauncherStyle.rowIndicatorSelectedOpacity : 0))
                .frame(width: CompactLauncherStyle.rowIndicatorWidth, height: CompactLauncherStyle.rowIndicatorHeight)

            ZStack {
                RoundedRectangle(cornerRadius: CompactLauncherStyle.rowIconCornerRadius, style: .continuous)
                    .fill(
                        isSelected
                            ? Color.accentColor.opacity(CompactLauncherStyle.rowIconSelectedBackgroundOpacity)
                            : Color.white.opacity(CompactLauncherStyle.rowIconBackgroundOpacity)
                    )
                    .frame(width: CompactLauncherStyle.rowIconSize, height: CompactLauncherStyle.rowIconSize)

                Image(systemName: itemSymbol(for: item))
                    .font(.system(size: CompactLauncherStyle.rowSymbolSize, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            }

            VStack(alignment: .leading, spacing: CompactLauncherStyle.rowTextSpacing) {
                switch item {
                case let .command(command):
                    highlightedText(command.command, font: .system(.headline, design: .monospaced, weight: .semibold))
                        .foregroundStyle(rowTitleColor(isSelected: isSelected))

                    highlightedText(command.summary, font: .caption)
                        .foregroundStyle(rowTertiaryTextColor(isSelected: isSelected))
                        .lineLimit(1)
                case let .window(result):
                    highlightedText(result.window.title.isEmpty ? "Untitled Window" : result.window.title, font: .headline)
                        .foregroundStyle(rowTitleColor(isSelected: isSelected))
                        .lineLimit(1)

                    HStack(spacing: CompactLauncherStyle.rowDetailSpacing) {
                        highlightedText(result.window.appName, font: .subheadline.weight(.medium))
                            .foregroundStyle(rowSecondaryTextColor(isSelected: isSelected))
                            .lineLimit(1)

                        Circle()
                            .fill(Color.secondary.opacity(CompactLauncherStyle.rowDividerOpacity))
                            .frame(width: CompactLauncherStyle.rowDividerSize, height: CompactLauncherStyle.rowDividerSize)

                        highlightedText(result.window.screenName, font: .caption)
                            .foregroundStyle(rowTertiaryTextColor(isSelected: isSelected))
                            .lineLimit(1)

                        if result.window.isMinimized {
                            Text("Minimized")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(rowTertiaryTextColor(isSelected: isSelected))
                                .padding(.horizontal, CompactLauncherStyle.rowBadgeHorizontalPadding)
                                .padding(.vertical, CompactLauncherStyle.rowBadgeVerticalPadding)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(Color.white.opacity(CompactLauncherStyle.rowBadgeBackgroundOpacity))
                                )
                        }
                    }
                case let .app(result):
                    highlightedText(result.app.appName, font: .headline)
                        .foregroundStyle(rowTitleColor(isSelected: isSelected))
                        .lineLimit(1)

                    HStack(spacing: CompactLauncherStyle.rowDetailSpacing) {
                        highlightedText(result.app.bundleID ?? "No bundle identifier", font: .caption)
                            .foregroundStyle(rowSecondaryTextColor(isSelected: isSelected))
                            .lineLimit(1)

                        if result.app.isActive {
                            Text("Active")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(rowTertiaryTextColor(isSelected: isSelected))
                                .padding(.horizontal, CompactLauncherStyle.rowBadgeHorizontalPadding)
                                .padding(.vertical, CompactLauncherStyle.rowBadgeVerticalPadding)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(Color.white.opacity(CompactLauncherStyle.rowBadgeBackgroundOpacity))
                                )
                        }
                    }
                }
            }

            Spacer()
        }
        .padding(.horizontal, CompactLauncherStyle.rowHorizontalPadding)
        .padding(.vertical, CompactLauncherStyle.rowVerticalPadding)
        .frame(minHeight: CompactLauncherStyle.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.rowCornerRadius, style: .continuous)
                .fill(rowBackgroundColor(isSelected: isSelected, isHovered: isHovered))
        )
        .overlay(
            RoundedRectangle(cornerRadius: CompactLauncherStyle.rowCornerRadius, style: .continuous)
                .strokeBorder(
                    rowBorderColor(isSelected: isSelected, isHovered: isHovered),
                    lineWidth: CompactLauncherStyle.rowBorderLineWidth
                )
        )
        .contentShape(Rectangle())
        .scaleEffect(isHovered && !isSelected ? CompactLauncherStyle.rowHoverScale : 1)
        .animation(.easeOut(duration: CompactLauncherStyle.rowSelectionAnimationDuration), value: isSelected)
        .animation(.easeOut(duration: CompactLauncherStyle.rowHoverAnimationDuration), value: isHovered)
    }

    private func itemSymbol(for item: LauncherListItem) -> String {
        switch item {
        case .command:
            return "chevron.forward"
        case .window:
            return "macwindow"
        case .app:
            return "app.badge"
        }
    }

    private func itemActionSymbol(for item: LauncherListItem) -> String {
        switch item {
        case .command:
            return "arrow.turn.down.left"
        case .window:
            return "arrow.up.forward.app"
        case .app:
            return "arrow.up.right.square"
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
            return Color.orange.opacity(CompactLauncherStyle.inputBorderWarningOpacity)
        }

        if let message = viewModel.state.message, message.kind == .error {
            return Color.red.opacity(CompactLauncherStyle.inputBorderWarningOpacity)
        }

        return Color.white.opacity(CompactLauncherStyle.inputBorderDefaultOpacity)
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

    private var searchTerms: [String] {
        let tokens = viewModel.inputText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)

        return tokens
            .dropFirst(tokens.first?.hasPrefix("/") == true ? 1 : 0)
            .map { token in
                guard let separator = token.firstIndex(of: ":") else {
                    return token
                }

                let valueStart = token.index(after: separator)
                return String(token[valueStart...])
            }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= CompactLauncherStyle.minimumSearchTermLength }
    }

    private var hasSearchTerms: Bool {
        searchTerms.isEmpty == false
    }

    @ViewBuilder
    private func highlightedText(_ text: String, font: Font) -> some View {
        if let attributed = highlightedAttributedString(for: text) {
            Text(attributed)
                .font(font)
        } else {
            Text(text)
                .font(font)
        }
    }

    private func highlightedAttributedString(for text: String) -> AttributedString? {
        guard hasSearchTerms, text.isEmpty == false else {
            return nil
        }

        var attributed = AttributedString(text)
        var didHighlight = false
        let lowered = text.lowercased()

        for term in searchTerms {
            let loweredTerm = term.lowercased()
            var searchStart = lowered.startIndex

            while searchStart < lowered.endIndex,
                  let range = lowered.range(of: loweredTerm, range: searchStart..<lowered.endIndex) {
                let lowerDistance = lowered.distance(from: lowered.startIndex, to: range.lowerBound)
                let upperDistance = lowered.distance(from: lowered.startIndex, to: range.upperBound)
                let start = attributed.index(attributed.startIndex, offsetByCharacters: lowerDistance)
                let end = attributed.index(attributed.startIndex, offsetByCharacters: upperDistance)

                attributed[start..<end].foregroundColor = .accentColor
                attributed[start..<end].backgroundColor = Color.accentColor.opacity(CompactLauncherStyle.highlightBackgroundOpacity)
                attributed[start..<end].font = .system(size: CompactLauncherStyle.highlightFontSize, weight: .semibold)

                didHighlight = true
                searchStart = range.upperBound
            }
        }

        return didHighlight ? attributed : nil
    }

    private func rowTitleColor(isSelected: Bool) -> Color {
        isSelected ? .primary : Color.primary.opacity(0.96)
    }

    private func rowSecondaryTextColor(isSelected: Bool) -> Color {
        isSelected ? Color.primary.opacity(0.72) : Color.secondary.opacity(0.92)
    }

    private func rowTertiaryTextColor(isSelected: Bool) -> Color {
        isSelected ? Color.primary.opacity(0.56) : Color.secondary.opacity(0.74)
    }

    private func rowBackgroundColor(isSelected: Bool, isHovered: Bool) -> Color {
        if isSelected {
            return Color.accentColor.opacity(CompactLauncherStyle.rowSelectedBackgroundOpacity)
        }

        if isHovered {
            return Color.white.opacity(CompactLauncherStyle.rowHoverBackgroundOpacity)
        }

        return Color.white.opacity(CompactLauncherStyle.rowDefaultBackgroundOpacity)
    }

    private func rowBorderColor(isSelected: Bool, isHovered: Bool) -> Color {
        if isSelected {
            return Color.accentColor.opacity(CompactLauncherStyle.rowSelectedBorderOpacity)
        }

        if isHovered {
            return Color.white.opacity(CompactLauncherStyle.rowHoverBorderOpacity)
        }

        return Color.white.opacity(CompactLauncherStyle.rowDefaultBorderOpacity)
    }

    private func scrollSelectionIfNeeded(with proxy: ScrollViewProxy) {
        guard
            let selectedIndex = viewModel.state.selectedIndex,
            viewModel.state.items.indices.contains(selectedIndex)
        else {
            return
        }

        withAnimation(.easeOut(duration: CompactLauncherStyle.scrollAnimationDuration)) {
            proxy.scrollTo(viewModel.state.items[selectedIndex].id, anchor: .center)
        }
    }
}

private struct CompactLauncherMeasuredSizePreferenceKey: PreferenceKey {
    static let defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

private struct SharedLauncherStatusMessage {
    let symbolName: String
    let tint: Color
    let text: String
}

private struct LauncherInputField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let isFocused: Bool
    let font: NSFont
    let onSubmit: () -> Void
    let onTab: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            onSubmit: onSubmit,
            onTab: onTab,
            onMoveUp: onMoveUp,
            onMoveDown: onMoveDown
        )
    }

    func makeNSView(context: Context) -> LauncherNSTextField {
        let textField = LauncherNSTextField()
        textField.delegate = context.coordinator
        textField.placeholderString = placeholder
        textField.font = font
        textField.textColor = .labelColor
        textField.isBordered = false
        textField.isBezeled = false
        textField.bezelStyle = .squareBezel
        textField.backgroundColor = .clear
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.isAutomaticTextCompletionEnabled = false
        textField.lineBreakMode = .byClipping
        textField.usesSingleLineMode = true
        textField.maximumNumberOfLines = 1
        textField.stringValue = text
        context.coordinator.textField = textField
        return textField
    }

    func updateNSView(_ nsView: LauncherNSTextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.onSubmit = onSubmit
        context.coordinator.onTab = onTab
        context.coordinator.onMoveUp = onMoveUp
        context.coordinator.onMoveDown = onMoveDown
        nsView.placeholderString = placeholder
        nsView.font = font

        if nsView.stringValue != text {
            nsView.stringValue = text
            context.coordinator.moveInsertionPointToEnd()
        }

        if isFocused {
            context.coordinator.focusIfNeeded()
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        weak var textField: LauncherNSTextField?
        var text: Binding<String>
        var onSubmit: () -> Void
        var onTab: () -> Void
        var onMoveUp: () -> Void
        var onMoveDown: () -> Void

        init(
            text: Binding<String>,
            onSubmit: @escaping () -> Void,
            onTab: @escaping () -> Void,
            onMoveUp: @escaping () -> Void,
            onMoveDown: @escaping () -> Void
        ) {
            self.text = text
            self.onSubmit = onSubmit
            self.onTab = onTab
            self.onMoveUp = onMoveUp
            self.onMoveDown = onMoveDown
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let textField else { return }
            guard text.wrappedValue != textField.stringValue else { return }
            AppLogger.ui.debug(
                "Launcher text field emitted controlTextDidChange: \(textField.stringValue, privacy: .public)"
            )
            text.wrappedValue = textField.stringValue
        }

        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            switch commandSelector {
            case #selector(NSResponder.insertTab(_:)):
                onTab()
                moveInsertionPointToEnd()
                return true
            case #selector(NSResponder.insertNewline(_:)):
                onSubmit()
                return true
            case #selector(NSResponder.moveUp(_:)):
                onMoveUp()
                return true
            case #selector(NSResponder.moveDown(_:)):
                onMoveDown()
                return true
            default:
                return false
            }
        }

        func focusIfNeeded() {
            guard let textField, let window = textField.window else { return }
            guard window.firstResponder !== textField.currentEditor() else { return }
            guard window.firstResponder !== textField else {
                moveInsertionPointToEnd()
                return
            }

            window.makeFirstResponder(textField)
            moveInsertionPointToEnd()
        }

        func moveInsertionPointToEnd() {
            guard let textField else { return }

            if let editor = textField.currentEditor() {
                let location = textField.stringValue.utf16.count
                editor.selectedRange = NSRange(location: location, length: 0)
                return
            }

            textField.pendingSelectionLocation = textField.stringValue.utf16.count
        }
    }
}

private final class LauncherNSTextField: NSTextField {
    var pendingSelectionLocation: Int?

    override func becomeFirstResponder() -> Bool {
        let becameFirstResponder = super.becomeFirstResponder()
        guard becameFirstResponder, let pendingSelectionLocation else { return becameFirstResponder }
        currentEditor()?.selectedRange = NSRange(location: pendingSelectionLocation, length: 0)
        self.pendingSelectionLocation = nil
        return becameFirstResponder
    }
}
