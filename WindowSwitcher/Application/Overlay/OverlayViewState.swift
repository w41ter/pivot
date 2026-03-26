import Foundation

struct OverlayViewState: Equatable {
    enum Content: Equatable {
        case placeholder
        case permissionRequired
    }

    let isVisible: Bool
    let content: Content
    let accessibilityStatus: AccessibilityStatus
    let title: String
    let statusMessage: String

    static let hidden = OverlayViewState(
        isVisible: false,
        content: .placeholder,
        accessibilityStatus: .notDetermined,
        title: "Overlay Hidden",
        statusMessage: "Idle. Waiting for permission, hotkey, and window services."
    )

    static let placeholderVisible = OverlayViewState(
        isVisible: true,
        content: .placeholder,
        accessibilityStatus: .authorized,
        title: "Visible placeholder overlay",
        statusMessage: "Overlay shell is active. Search and discovery wiring will arrive in Milestone 1."
    )

    static func permissionRequired(status: AccessibilityStatus) -> OverlayViewState {
        OverlayViewState(
            isVisible: true,
            content: .permissionRequired,
            accessibilityStatus: status,
            title: "Accessibility Permission Required",
            statusMessage: status.guidanceMessage
        )
    }
}
