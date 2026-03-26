import Combine
import Foundation

@MainActor
final class StatusCoordinator: ObservableObject {
    @Published private(set) var appStatus: AppStatus
    @Published private(set) var accessibilityStatus: AccessibilityStatus
    @Published private(set) var hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus

    init(
        accessibilityStatus: AccessibilityStatus = .notDetermined,
        hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus = .inactive
    ) {
        self.accessibilityStatus = accessibilityStatus
        self.hotkeyRegistrationStatus = hotkeyRegistrationStatus
        self.appStatus = Self.deriveAppStatus(
            accessibilityStatus: accessibilityStatus,
            hotkeyRegistrationStatus: hotkeyRegistrationStatus
        )
    }

    func updateAccessibilityStatus(_ status: AccessibilityStatus) {
        accessibilityStatus = status
        recomputeAppStatus()
    }

    func updateHotkeyRegistrationStatus(_ status: GlobalHotkeyRegistrationStatus) {
        hotkeyRegistrationStatus = status
        recomputeAppStatus()
    }

    static func deriveAppStatus(
        accessibilityStatus: AccessibilityStatus,
        hotkeyRegistrationStatus: GlobalHotkeyRegistrationStatus
    ) -> AppStatus {
        guard accessibilityStatus == .authorized else {
            return .accessibilityPermissionMissing
        }

        guard hotkeyRegistrationStatus.isRegistered else {
            return .hotkeyUnavailable
        }

        return .ready
    }

    private func recomputeAppStatus() {
        appStatus = Self.deriveAppStatus(
            accessibilityStatus: accessibilityStatus,
            hotkeyRegistrationStatus: hotkeyRegistrationStatus
        )
    }
}
