import Foundation

struct OverlayViewState: Equatable {
    enum Content: Equatable {
        case windowList
        case permissionRequired
    }

    let isVisible: Bool
    let content: Content
    let accessibilityStatus: AccessibilityStatus
    let title: String
    let statusMessage: String
    let windows: [WindowRecord]

    static let hidden = OverlayViewState(
        isVisible: false,
        content: .windowList,
        accessibilityStatus: .notDetermined,
        title: "Overlay Hidden",
        statusMessage: "Idle. Waiting for permission, hotkey, and window services.",
        windows: []
    )

    static func discoveredWindows(_ windows: [WindowRecord], statusMessage: String) -> OverlayViewState {
        OverlayViewState(
            isVisible: true,
            content: .windowList,
            accessibilityStatus: .authorized,
            title: "Discovered Windows",
            statusMessage: statusMessage,
            windows: windows
        )
    }

    static let placeholderVisible = OverlayViewState(
        isVisible: true,
        content: .windowList,
        accessibilityStatus: .authorized,
        title: "Discovered Windows",
        statusMessage: "Overlay shell is active. Load a snapshot to inspect candidate windows.",
        windows: []
    )

    static func permissionRequired(status: AccessibilityStatus) -> OverlayViewState {
        OverlayViewState(
            isVisible: true,
            content: .permissionRequired,
            accessibilityStatus: status,
            title: "Accessibility Permission Required",
            statusMessage: status.guidanceMessage,
            windows: []
        )
    }
}
