import Foundation

struct OverlayViewState: Equatable {
    enum Content: Equatable {
        case windowList
        case permissionRequired
    }

    let isVisible: Bool
    let queryText: String
    let results: [WindowSearchResult]
    let selectedIndex: Int?
    let permissionState: AccessibilityStatus
    let errorMessage: String?
    let isLoading: Bool

    var content: Content {
        permissionState == .authorized ? .windowList : .permissionRequired
    }

    var accessibilityStatus: AccessibilityStatus { permissionState }

    var title: String {
        switch content {
        case .windowList:
            return "Window Search"
        case .permissionRequired:
            return "Accessibility Permission Required"
        }
    }

    var statusMessage: String {
        if let errorMessage, errorMessage.isEmpty == false {
            return errorMessage
        }

        switch content {
        case .windowList:
            if isLoading {
                return "Activating selected window..."
            }

            if queryText.isEmpty {
                return results.isEmpty
                    ? "No switchable windows are available in the current snapshot."
                    : "Type to filter results, use arrows to move, Return to switch, and Escape to dismiss."
            }

            return results.isEmpty
                ? "No switchable windows match the current query."
                : "Use arrows to move, Return to switch, and Escape to dismiss."
        case .permissionRequired:
            return permissionState.guidanceMessage
        }
    }

    var windows: [WindowRecord] { results.map(\.window) }

    static let hidden = OverlayViewState(
        isVisible: false,
        queryText: "",
        results: [],
        selectedIndex: nil,
        permissionState: .notDetermined,
        errorMessage: "Idle. Waiting for the next overlay invocation.",
        isLoading: false
    )

    static func discoveredWindows(_ windows: [WindowRecord], statusMessage: String) -> OverlayViewState {
        OverlayViewState(
            isVisible: true,
            queryText: "",
            results: windows.map { WindowSearchResult(window: $0, score: 0, matchReasons: []) },
            selectedIndex: windows.isEmpty ? nil : 0,
            permissionState: .authorized,
            errorMessage: statusMessage,
            isLoading: false
        )
    }

    static let placeholderVisible = OverlayViewState(
        isVisible: true,
        queryText: "",
        results: [],
        selectedIndex: nil,
        permissionState: .authorized,
        errorMessage: "Window search is ready.",
        isLoading: false
    )

    static func permissionRequired(status: AccessibilityStatus) -> OverlayViewState {
        OverlayViewState(
            isVisible: true,
            queryText: "",
            results: [],
            selectedIndex: nil,
            permissionState: status,
            errorMessage: nil,
            isLoading: false
        )
    }
}
