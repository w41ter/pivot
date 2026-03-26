import Foundation

enum AppStatus: Equatable {
    case ready
    case accessibilityPermissionMissing
    case hotkeyInactive
    case hotkeyUnavailable(reason: String)

    var displayName: String {
        switch self {
        case .ready:
            "Ready"
        case .accessibilityPermissionMissing:
            "Accessibility Permission Missing"
        case .hotkeyInactive:
            "Hotkey Starting"
        case .hotkeyUnavailable:
            "Hotkey Unavailable"
        }
    }

    var detailMessage: String {
        switch self {
        case .ready:
            "Window Switcher is ready in the background."
        case .accessibilityPermissionMissing:
            "Accessibility permission is required before window discovery and activation can work."
        case .hotkeyInactive:
            "Global hotkey registration is still starting."
        case .hotkeyUnavailable(let reason):
            reason
        }
    }

    var menuBarSymbolName: String {
        switch self {
        case .ready:
            "checkmark.circle"
        case .accessibilityPermissionMissing:
            "figure.wave.circle"
        case .hotkeyInactive:
            "clock.badge.exclamationmark"
        case .hotkeyUnavailable:
            "exclamationmark.triangle"
        }
    }

    var menuBarStatusLine: String {
        switch self {
        case .ready:
            "Status: Ready"
        case .accessibilityPermissionMissing:
            "Status: Accessibility Permission Missing"
        case .hotkeyInactive:
            "Status: Hotkey Starting"
        case .hotkeyUnavailable:
            "Status: Hotkey Unavailable"
        }
    }

    var menuBarHint: String {
        "Window Switcher. \(menuBarStatusLine). \(detailMessage)"
    }
}
