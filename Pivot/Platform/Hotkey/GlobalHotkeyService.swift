import Foundation

@MainActor
protocol GlobalHotkeyListening: AnyObject {
    var hotkey: GlobalHotkey { get }
    var registrationStatus: GlobalHotkeyRegistrationStatus { get }
    func setHandler(_ handler: @escaping @MainActor () -> Void)
    func setRegistrationStatusHandler(_ handler: @escaping @MainActor (GlobalHotkeyRegistrationStatus) -> Void)
    func start()
    func stop()
    func updateHotkey(_ hotkey: GlobalHotkey)
}

@MainActor
final class GlobalHotkeyService: GlobalHotkeyListening {
    private(set) var hotkey: GlobalHotkey
    private(set) var registrationStatus: GlobalHotkeyRegistrationStatus {
        didSet {
            guard oldValue != registrationStatus else { return }
            registrationStatusHandler?(registrationStatus)
        }
    }

    private let registry: HotkeyRegistryManaging
    private var registrationToken: HotkeyRegistrationToken?
    private var handler: (@MainActor () -> Void)?
    private var registrationStatusHandler: (@MainActor (GlobalHotkeyRegistrationStatus) -> Void)?
    private var isStarted = false

    init(
        hotkey: GlobalHotkey = .overlayToggle,
        registry: HotkeyRegistryManaging = HotkeyRegistry()
    ) {
        self.hotkey = hotkey
        self.registry = registry
        self.registrationStatus = .inactive(hotkey: hotkey)
    }

    func setHandler(_ handler: @escaping @MainActor () -> Void) {
        self.handler = handler
    }

    func setRegistrationStatusHandler(_ handler: @escaping @MainActor (GlobalHotkeyRegistrationStatus) -> Void) {
        registrationStatusHandler = handler
        handler(registrationStatus)
    }

    func start() {
        guard isStarted == false else { return }
        isStarted = true
        registry.start()
        registerLauncherHotkey()
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false

        if let registrationToken {
            registry.unregister(token: registrationToken)
            self.registrationToken = nil
        }

        registrationStatus = .inactive(hotkey: hotkey)
        AppLogger.platform.notice(
            "Unregistered launcher hotkey \(self.hotkey.displayName, privacy: .public)"
        )
    }

    func updateHotkey(_ hotkey: GlobalHotkey) {
        let previousHotkey = self.hotkey
        guard previousHotkey != hotkey else { return }

        self.hotkey = hotkey
        registrationStatus = .inactive(hotkey: hotkey)
        AppLogger.platform.notice(
            """
            Updating launcher hotkey from \(previousHotkey.displayName, privacy: .public) \
            to \(hotkey.displayName, privacy: .public)
            """
        )

        guard isStarted else { return }
        registerLauncherHotkey()
    }

    private func registerLauncherHotkey() {
        if let registrationToken {
            registry.unregister(token: registrationToken)
        }

        let token = registry.register(
            hotkey,
            namespace: .launcher
        ) { [weak self] in
            self?.handler?()
        }
        registrationToken = token
        syncRegistrationStatus(for: token)
    }

    private func syncRegistrationStatus(for token: HotkeyRegistrationToken) {
        registrationStatus = registry.registration(for: token)?.status ?? .inactive(hotkey: hotkey)
    }
}
