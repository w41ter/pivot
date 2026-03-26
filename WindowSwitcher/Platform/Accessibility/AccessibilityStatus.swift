import Foundation

enum AccessibilityStatus: Equatable {
    case authorized
    case denied
    case notDetermined

    var displayName: String {
        switch self {
        case .authorized:
            "Authorized"
        case .denied:
            "Denied"
        case .notDetermined:
            "Not Determined"
        }
    }

    var guidanceMessage: String {
        switch self {
        case .authorized:
            "Accessibility access is available. Window discovery and activation services can proceed."
        case .denied:
            "Accessibility access is required. Enable Window Switcher in System Settings > Privacy & Security > Accessibility."
        case .notDetermined:
            "Accessibility access has not been granted yet. The first meaningful invocation should trigger the system prompt."
        }
    }
}
