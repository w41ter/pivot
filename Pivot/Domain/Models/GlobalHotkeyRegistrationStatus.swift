import Foundation

enum HotkeyRegistrationStatus: Equatable, Sendable {
    case inactive(hotkey: GlobalHotkey)
    case registered(hotkey: GlobalHotkey)
    case unavailable(hotkey: GlobalHotkey, reason: String)

    var hotkey: GlobalHotkey {
        switch self {
        case .inactive(let hotkey), .registered(let hotkey), .unavailable(let hotkey, _):
            hotkey
        }
    }

    var failureReason: String? {
        if case .unavailable(_, let reason) = self {
            reason
        } else {
            nil
        }
    }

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
        case .inactive(let hotkey):
            "Global hotkey registration for \(hotkey.displayName) has not started yet."
        case .registered(let hotkey):
            "The global hotkey \(hotkey.displayName) is registered and ready."
        case .unavailable(_, let reason):
            reason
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

typealias GlobalHotkeyRegistrationStatus = HotkeyRegistrationStatus
