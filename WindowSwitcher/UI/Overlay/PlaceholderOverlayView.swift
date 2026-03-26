import SwiftUI

struct PlaceholderOverlayView: View {
    let state: OverlayViewState
    let onRequestAccessibilityPermission: () -> Void
    let onRefreshSnapshot: () -> Void
    let onActivateWindow: (WindowRecord) -> Void

    var body: some View {
        GroupBox("Overlay Shell") {
            VStack(alignment: .leading, spacing: 12) {
                Text(state.title)
                    .font(.headline)

                LabeledContent("Accessibility") {
                    Text(state.accessibilityStatus.displayName)
                }

                Text(state.statusMessage)
                    .foregroundStyle(.secondary)

                switch state.content {
                case .windowList:
                    HStack {
                        Text("Discovered windows")
                            .font(.callout.weight(.medium))

                        Spacer()

                        Button("Refresh Snapshot") {
                            onRefreshSnapshot()
                        }
                        .buttonStyle(.bordered)
                    }

                    if state.windows.isEmpty {
                        Text("No candidate windows are currently loaded.")
                            .font(.callout)
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 10) {
                                ForEach(state.windows) { window in
                                    Button {
                                        onActivateWindow(window)
                                    } label: {
                                        HStack(alignment: .top, spacing: 12) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(window.appName)
                                                    .font(.headline)

                                                Text(window.title)
                                                    .foregroundStyle(.primary)

                                                Text(window.screenName)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }

                                            Spacer()

                                            if window.isMinimized {
                                                Text("Minimized")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 6)
                                    }
                                    .buttonStyle(.plain)

                                    Divider()
                                }
                            }
                        }
                        .frame(minHeight: 220, maxHeight: 320)
                    }
                case .permissionRequired:
                    Text("Window discovery and activation stay blocked until Accessibility access is granted.")
                        .font(.callout)

                    Button("Request Accessibility Permission") {
                        onRequestAccessibilityPermission()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
