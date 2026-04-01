import Combine
import Foundation

@MainActor
final class StatusCoordinator: ObservableObject {
    @Published private(set) var sharedStatus: SharedAppStatus

    var appStatus: AppStatus { sharedStatus.appStatus }
    var accessibilityStatus: AccessibilityStatus { sharedStatus.accessibilityStatus }
    var hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus { sharedStatus.hotkeyRegistrationStatus }

    init(
        accessibilityStatus: AccessibilityStatus = .notDetermined,
        hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus = .inactive(hotkey: .overlayToggle)
    ) {
        self.sharedStatus = SharedAppStatus(
            accessibilityStatus: accessibilityStatus,
            hotkeyRegistrationStatus: hotkeyRegistrationStatus
        )
    }

    func updateAccessibilityStatus(_ status: AccessibilityStatus) {
        sharedStatus = SharedAppStatus(
            accessibilityStatus: status,
            hotkeyRegistrationStatus: sharedStatus.hotkeyRegistrationStatus
        )
    }

    func updateHotkeyRegistrationStatus(_ status: GlobalHotkeyRegistrationStatus) {
        sharedStatus = SharedAppStatus(
            accessibilityStatus: sharedStatus.accessibilityStatus,
            hotkeyRegistrationStatus: status
        )
    }

    static func deriveAppStatus(
        accessibilityStatus: AccessibilityStatus,
        hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus
    ) -> AppStatus {
        SharedAppStatus.deriveAppStatus(
            accessibilityStatus: accessibilityStatus,
            hotkeyRegistrationStatus: hotkeyRegistrationStatus
        )
    }
}
