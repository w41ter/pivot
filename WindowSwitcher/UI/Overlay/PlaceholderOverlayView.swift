import SwiftUI

struct PlaceholderOverlayView: View {
    @ObservedObject var viewModel: OverlayViewModel
    let onRefreshSnapshot: () -> Void
    let onOpenSettings: () -> Void
    let onRequestAccessibilityPermission: () -> Void
    let onRefreshAccessibilityStatus: () -> Void

    @FocusState private var isQueryFocused: Bool

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 16) {
                header

                if viewModel.state.content == .permissionRequired {
                    permissionContent
                } else {
                    searchContent
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(4)
        } label: {
            Text("Overlay")
                .font(.headline)
        }
        .onAppear {
            viewModel.onAppear()
            DispatchQueue.main.async {
                isQueryFocused = viewModel.state.content == .windowList
            }
        }
        .onChange(of: viewModel.state.isVisible) { _, isVisible in
            if isVisible {
                DispatchQueue.main.async {
                    isQueryFocused = viewModel.state.content == .windowList
                }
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

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(viewModel.state.title)
                    .font(.title3.weight(.semibold))

                Spacer()

                Text(viewModel.state.accessibilityStatus.displayName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(viewModel.state.content == .windowList ? Color.secondary : Color.orange)
            }

            Text(viewModel.state.statusMessage)
                .font(.callout)
                .foregroundStyle(viewModel.state.errorMessage == nil ? Color.secondary : Color.orange)
        }
    }

    private var permissionContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Search and activation stay blocked until Accessibility access is granted.")
                .font(.callout)

            HStack(spacing: 12) {
                Button("Open Settings") {
                    onOpenSettings()
                }

                Button("Request Accessibility Permission") {
                    onRequestAccessibilityPermission()
                }

                Button("Refresh Status") {
                    onRefreshAccessibilityStatus()
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var searchContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                TextField("/win vscode title:cloud", text: Binding(
                    get: { viewModel.state.queryText },
                    set: { viewModel.onQueryChanged($0) }
                ))
                .textFieldStyle(.roundedBorder)
                .focused($isQueryFocused)
                .onSubmit {
                    Task {
                        await viewModel.confirmSelection()
                    }
                }

                Button("Refresh Snapshot") {
                    onRefreshSnapshot()
                }
                .buttonStyle(.bordered)
            }

            if let errorMessage = viewModel.state.errorMessage, viewModel.state.results.isEmpty {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(.orange)
            }

            if viewModel.state.results.isEmpty {
                ContentUnavailableView(
                    "No Results",
                    systemImage: "rectangle.stack.badge.magnifyingglass",
                    description: Text(viewModel.state.statusMessage)
                )
                .frame(maxWidth: .infinity)
                .frame(minHeight: 220)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(viewModel.state.results.enumerated()), id: \.element.id) { index, result in
                            Button {
                                viewModel.selectResult(at: index)
                                Task {
                                    await viewModel.confirmSelection()
                                }
                            } label: {
                                resultRow(result: result, isSelected: viewModel.state.selectedIndex == index)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(minHeight: 240, maxHeight: 340)
            }
        }
    }

    private func resultRow(result: WindowSearchResult, isSelected: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.secondary.opacity(0.18))
                .frame(width: 10)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(result.window.appName)
                        .font(.headline)

                    if result.window.isMinimized {
                        Text("Minimized")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.secondary.opacity(0.16), in: Capsule())
                    }

                    Spacer()

                    Text(result.window.screenName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(result.window.title)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                HStack {
                    Text(result.matchExplanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    Text(result.score, format: .number.precision(.fractionLength(0...1)))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isSelected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1)
        )
    }
}
