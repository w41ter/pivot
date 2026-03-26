import Foundation

enum AppStatus: Equatable {
    case ready
    case accessibilityPermissionMissing
    case hotkeyUnavailable

    var displayName: String {
        switch self {
        case .ready:
            "Ready"
        case .accessibilityPermissionMissing:
            "Accessibility Permission Missing"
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
        case .hotkeyUnavailable:
            "The configured global hotkey could not be registered."
        }
    }

    var menuBarSymbolName: String {
        switch self {
        case .ready:
            "checkmark.circle"
        case .accessibilityPermissionMissing:
            "figure.wave.circle"
        case .hotkeyUnavailable:
            "exclamationmark.triangle"
        }
    }
}
