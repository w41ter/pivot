import Carbon.HIToolbox
import Foundation

protocol GlobalHotkeyListening: AnyObject {
    var hotkey: GlobalHotkey { get }
    var registrationStatus: GlobalHotkeyRegistrationStatus { get }
    func setHandler(_ handler: @escaping @MainActor () -> Void)
    func setRegistrationStatusHandler(_ handler: @escaping @MainActor (GlobalHotkeyRegistrationStatus) -> Void)
    func start()
    func stop()
    func updateHotkey(_ hotkey: GlobalHotkey)
}

final class GlobalHotkeyService: GlobalHotkeyListening {
    private static let hotKeySignature = fourCharCode("WSHK")

    private(set) var hotkey: GlobalHotkey

    private let hotKeyID = UInt32(1)
    private var eventHandlerRef: EventHandlerRef?
    private var eventHotKeyRef: EventHotKeyRef?
    private var handler: (@MainActor () -> Void)?
    private var registrationStatusHandler: (@MainActor (GlobalHotkeyRegistrationStatus) -> Void)?
    private var isStarted = false

    private(set) var registrationStatus: GlobalHotkeyRegistrationStatus {
        didSet {
            guard oldValue != registrationStatus else { return }

            Task { @MainActor [registrationStatus, registrationStatusHandler] in
                registrationStatusHandler?(registrationStatus)
            }
        }
    }

    init(hotkey: GlobalHotkey = .overlayToggle) {
        self.hotkey = hotkey
        self.registrationStatus = .inactive(hotkey: hotkey)
    }

    deinit {
        stop()
    }

    func setHandler(_ handler: @escaping @MainActor () -> Void) {
        self.handler = handler
    }

    func setRegistrationStatusHandler(_ handler: @escaping @MainActor (GlobalHotkeyRegistrationStatus) -> Void) {
        registrationStatusHandler = handler

        Task { @MainActor [registrationStatus] in
            handler(registrationStatus)
        }
    }

    func start() {
        guard isStarted == false else { return }
        isStarted = true

        guard installEventHandlerIfNeeded() else { return }
        registerCurrentHotkey()
    }

    func stop() {
        guard isStarted else { return }

        unregisterCurrentHotkey()

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }

        isStarted = false
        registrationStatus = .inactive(hotkey: hotkey)
        AppLogger.platform.notice(
            "Unregistered global hotkey \(self.hotkey.displayName, privacy: .public)"
        )
    }

    func updateHotkey(_ hotkey: GlobalHotkey) {
        let previousHotkey = self.hotkey
        guard previousHotkey != hotkey else { return }

        self.hotkey = hotkey
        registrationStatus = .inactive(hotkey: hotkey)
        AppLogger.platform.notice(
            """
            Updating global hotkey from \(previousHotkey.displayName, privacy: .public) \
            to \(hotkey.displayName, privacy: .public)
            """
        )

        guard isStarted else { return }
        guard installEventHandlerIfNeeded() else { return }

        unregisterCurrentHotkey()
        registerCurrentHotkey()
    }

    private func installEventHandlerIfNeeded() -> Bool {
        guard eventHandlerRef == nil else { return true }

        let eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, event, userData in
                guard let userData else { return noErr }
                let service = Unmanaged<GlobalHotkeyService>.fromOpaque(userData).takeUnretainedValue()
                service.handleHotkeyEvent(event)
                return noErr
            },
            1,
            [eventSpec],
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )

        guard installStatus == noErr else {
            isStarted = false
            registrationStatus = .unavailable(
                hotkey: hotkey,
                reason: "The hotkey event handler could not be installed (Carbon status \(installStatus))."
            )
            AppLogger.platform.error(
                "Failed to install global hotkey event handler with status \(installStatus, privacy: .public)"
            )
            return false
        }

        return true
    }

    private func registerCurrentHotkey() {
        unregisterCurrentHotkey()

        let carbonHotKeyID = EventHotKeyID(
            signature: Self.hotKeySignature,
            id: hotKeyID
        )
        let registerStatus = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.carbonModifiers,
            carbonHotKeyID,
            GetEventDispatcherTarget(),
            0,
            &eventHotKeyRef
        )

        guard registerStatus == noErr else {
            registrationStatus = .unavailable(
                hotkey: hotkey,
                reason: "The global hotkey \(hotkey.displayName) could not be registered (Carbon status \(registerStatus))."
            )
            AppLogger.platform.error(
                "Failed to register global hotkey \(self.hotkey.displayName, privacy: .public) with status \(registerStatus, privacy: .public)"
            )
            return
        }

        registrationStatus = .registered(hotkey: hotkey)
        AppLogger.platform.notice(
            "Registered global hotkey \(self.hotkey.displayName, privacy: .public)"
        )
    }

    private func unregisterCurrentHotkey() {
        guard let eventHotKeyRef else { return }
        UnregisterEventHotKey(eventHotKeyRef)
        self.eventHotKeyRef = nil
    }

    private func handleHotkeyEvent(_ event: EventRef?) {
        guard let event else { return }

        var receivedHotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &receivedHotKeyID
        )

        guard status == noErr else {
            AppLogger.platform.error(
                "Failed to read global hotkey event payload with status \(status, privacy: .public)"
            )
            return
        }

        guard receivedHotKeyID.signature == Self.hotKeySignature, receivedHotKeyID.id == hotKeyID else {
            return
        }

        AppLogger.platform.info(
            "Global hotkey invoked: \(self.hotkey.displayName, privacy: .public)"
        )

        Task { @MainActor [handler] in
            handler?()
        }
    }
}

private func fourCharCode(_ value: String) -> OSType {
    value.utf8.reduce(0) { partialResult, scalar in
        (partialResult << 8) + OSType(scalar)
    }
}
