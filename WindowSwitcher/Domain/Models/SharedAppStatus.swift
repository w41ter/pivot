import Foundation

struct SharedAppStatus: Equatable {
    var accessibilityStatus: AccessibilityStatus
    var hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus

    var appStatus: AppStatus {
        Self.deriveAppStatus(
            accessibilityStatus: accessibilityStatus,
            hotkeyRegistrationStatus: hotkeyRegistrationStatus
        )
    }

    static func deriveAppStatus(
        accessibilityStatus: AccessibilityStatus,
        hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus
    ) -> AppStatus {
        guard accessibilityStatus == .authorized else {
            return .accessibilityPermissionMissing
        }

        switch hotkeyRegistrationStatus {
        case .inactive:
            return .hotkeyInactive
        case .registered:
            return .ready
        case .unavailable(_, let reason):
            return .hotkeyUnavailable(reason: reason)
        }
    }
}
