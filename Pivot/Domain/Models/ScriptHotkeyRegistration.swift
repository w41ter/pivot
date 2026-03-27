import Foundation

struct ScriptHotkeyRegistration: Identifiable, Equatable, Sendable {
    let token: HotkeyRegistrationToken
    let namespace: HotkeyNamespace
    let hotkey: GlobalHotkey
    let registrationStatus: HotkeyRegistrationStatus

    var id: HotkeyRegistrationToken { token }
    var failureReason: String? { registrationStatus.failureReason }

    init(
        token: HotkeyRegistrationToken,
        namespace: HotkeyNamespace,
        hotkey: GlobalHotkey,
        registrationStatus: HotkeyRegistrationStatus
    ) {
        self.token = token
        self.namespace = namespace
        self.hotkey = hotkey
        self.registrationStatus = registrationStatus
    }

    init(registration: HotkeyRegistration) {
        self.init(
            token: registration.token,
            namespace: registration.namespace,
            hotkey: registration.hotkey,
            registrationStatus: registration.status
        )
    }
}
