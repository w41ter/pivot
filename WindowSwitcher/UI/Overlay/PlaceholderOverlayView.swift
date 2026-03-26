import SwiftUI

struct PlaceholderOverlayView: View {
    let state: OverlayViewState
    let onRequestAccessibilityPermission: () -> Void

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
                case .placeholder:
                    Text("Next milestone work will replace this placeholder with the real floating panel and searchable result list.")
                        .font(.callout)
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
