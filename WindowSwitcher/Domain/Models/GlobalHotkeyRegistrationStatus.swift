import Foundation

enum GlobalHotkeyRegistrationStatus: Equatable {
    case inactive
    case registered
    case unavailable(message: String)

    var displayName: String {
        switch self {
        case .inactive:
            "Inactive"
        case .registered:
            "Registered"
        case .unavailable:
            "Unavailable"
        }
    }

    var guidanceMessage: String {
        switch self {
        case .inactive:
            "Global hotkey registration has not started yet."
        case .registered:
            "The global hotkey is registered and ready."
        case .unavailable(let message):
            message
        }
    }

    var isRegistered: Bool {
        if case .registered = self {
            true
        } else {
            false
        }
    }
}
