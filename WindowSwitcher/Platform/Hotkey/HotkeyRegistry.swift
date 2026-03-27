import Carbon.HIToolbox
import Foundation

enum HotkeyNamespace: String, Codable, Hashable, Sendable {
    case launcher
    case runtime
}

struct HotkeyRegistrationToken: RawRepresentable, Codable, Hashable, Sendable {
    let rawValue: String

    init(rawValue: String = UUID().uuidString) {
        self.rawValue = rawValue
    }
}

struct HotkeyRegistration: Equatable, Identifiable, Sendable {
    let token: HotkeyRegistrationToken
    let namespace: HotkeyNamespace
    let hotkey: GlobalHotkey
    let status: HotkeyRegistrationStatus

    var id: HotkeyRegistrationToken { token }
}

struct HotkeyRegistrationRequest: Sendable {
    let hotkey: GlobalHotkey
    let handler: @MainActor @Sendable () -> Void

    init(
        hotkey: GlobalHotkey,
        handler: @escaping @MainActor @Sendable () -> Void
    ) {
        self.hotkey = hotkey
        self.handler = handler
    }
}

struct HotkeyRegistryError: Error, Equatable, Sendable {
    let reason: String
}

@MainActor
protocol HotkeyRegistryManaging: AnyObject {
    var isStarted: Bool { get }
    var registrations: [HotkeyRegistration] { get }

    func start()
    func stop()
    @discardableResult
    func register(
        _ hotkey: GlobalHotkey,
        namespace: HotkeyNamespace,
        handler: @escaping @MainActor @Sendable () -> Void
    ) -> HotkeyRegistrationToken
    func unregister(token: HotkeyRegistrationToken)
    @discardableResult
    func replaceRegistrations(
        in namespace: HotkeyNamespace,
        with requests: [HotkeyRegistrationRequest]
    ) -> [HotkeyRegistrationToken]
    func registration(for token: HotkeyRegistrationToken) -> HotkeyRegistration?
    func registrations(in namespace: HotkeyNamespace) -> [HotkeyRegistration]
}

protocol HotkeyRegistering {
    func installEventHandler(_ dispatcher: @escaping @Sendable (UInt32) -> Void) -> Result<Void, HotkeyRegistryError>
    func uninstallEventHandler()
    func register(hotkey: GlobalHotkey, identifier: UInt32) -> Result<Void, HotkeyRegistryError>
    func unregister(identifier: UInt32)
}

@MainActor
final class HotkeyRegistry: HotkeyRegistryManaging {
    var isStarted = false

    var registrations: [HotkeyRegistration] {
        registrationOrder.compactMap { token in
            guard let record = records[token] else { return nil }
            return HotkeyRegistration(
                token: token,
                namespace: record.namespace,
                hotkey: record.hotkey,
                status: record.status
            )
        }
    }

    private struct RegistrationRecord {
        let namespace: HotkeyNamespace
        let hotkey: GlobalHotkey
        let identifier: UInt32
        let handler: @MainActor @Sendable () -> Void
        var status: HotkeyRegistrationStatus
    }

    private var records: [HotkeyRegistrationToken: RegistrationRecord] = [:]
    private var identifierToToken: [UInt32: HotkeyRegistrationToken] = [:]
    private var registrationOrder: [HotkeyRegistrationToken] = []
    private var nextIdentifier: UInt32 = 1
    private let registrar: HotkeyRegistering

    init(registrar: any HotkeyRegistering = CarbonHotkeyRegistrar()) {
        self.registrar = registrar
    }

    func start() {
        guard isStarted == false else { return }

        let installResult = registrar.installEventHandler { [weak self] identifier in
            Task { @MainActor [weak self] in
                self?.invokeHandler(for: identifier)
            }
        }

        switch installResult {
        case .success:
            isStarted = true
            registrationOrder.forEach(registerIfNeeded(token:))
        case .failure(let error):
            isStarted = false
            updateAllStatusesOnInstallerFailure(reason: error.reason)
        }
    }

    func stop() {
        registrationOrder.forEach(unregisterWithRegistrarIfNeeded(token:))
        registrar.uninstallEventHandler()
        isStarted = false

        for token in registrationOrder {
            guard var record = records[token] else { continue }
            record.status = .inactive(hotkey: record.hotkey)
            records[token] = record
        }
    }

    @discardableResult
    func register(
        _ hotkey: GlobalHotkey,
        namespace: HotkeyNamespace,
        handler: @escaping @MainActor @Sendable () -> Void
    ) -> HotkeyRegistrationToken {
        let token = HotkeyRegistrationToken()
        let identifier = nextIdentifier
        nextIdentifier += 1

        let record = RegistrationRecord(
            namespace: namespace,
            hotkey: hotkey,
            identifier: identifier,
            handler: handler,
            status: .inactive(hotkey: hotkey)
        )
        records[token] = record
        identifierToToken[identifier] = token
        registrationOrder.append(token)

        guard isStarted else { return token }
        registerIfNeeded(token: token)
        return token
    }

    func unregister(token: HotkeyRegistrationToken) {
        unregisterWithRegistrarIfNeeded(token: token)
        if let record = records[token] {
            identifierToToken[record.identifier] = nil
        }
        records[token] = nil
        registrationOrder.removeAll { $0 == token }
    }

    @discardableResult
    func replaceRegistrations(
        in namespace: HotkeyNamespace,
        with requests: [HotkeyRegistrationRequest]
    ) -> [HotkeyRegistrationToken] {
        registrations(in: namespace).forEach { unregister(token: $0.token) }
        return requests.map { request in
            register(
                request.hotkey,
                namespace: namespace,
                handler: request.handler
            )
        }
    }

    func registration(for token: HotkeyRegistrationToken) -> HotkeyRegistration? {
        guard let record = records[token] else { return nil }
        return HotkeyRegistration(
            token: token,
            namespace: record.namespace,
            hotkey: record.hotkey,
            status: record.status
        )
    }

    func registrations(in namespace: HotkeyNamespace) -> [HotkeyRegistration] {
        registrations.filter { $0.namespace == namespace }
    }

    private func registerIfNeeded(token: HotkeyRegistrationToken) {
        guard var record = records[token] else { return }

        let result = registrar.register(
            hotkey: record.hotkey,
            identifier: record.identifier
        )

        switch result {
        case .success:
            record.status = .registered(hotkey: record.hotkey)
            AppLogger.platform.notice(
                """
                Registered \(record.namespace.rawValue, privacy: .public) hotkey \
                \(record.hotkey.displayName, privacy: .public)
                """
            )
        case .failure(let error):
            record.status = .unavailable(
                hotkey: record.hotkey,
                reason: error.reason
            )
            AppLogger.platform.error(
                """
                Failed to register \(record.namespace.rawValue, privacy: .public) hotkey \
                \(record.hotkey.displayName, privacy: .public): \(error.reason, privacy: .public)
                """
            )
        }

        records[token] = record
    }

    private func unregisterWithRegistrarIfNeeded(token: HotkeyRegistrationToken) {
        guard let record = records[token] else { return }
        guard case .registered = record.status else { return }
        registrar.unregister(identifier: record.identifier)
    }

    private func updateAllStatusesOnInstallerFailure(reason: String) {
        for token in registrationOrder {
            guard var record = records[token] else { continue }
            record.status = .unavailable(
                hotkey: record.hotkey,
                reason: reason
            )
            records[token] = record
        }
        AppLogger.platform.error("Failed to install hotkey registry event handler: \(reason, privacy: .public)")
    }

    private func invokeHandler(for identifier: UInt32) {
        guard let token = identifierToToken[identifier], let record = records[token] else {
            return
        }

        AppLogger.platform.info(
            """
            Invoked \(record.namespace.rawValue, privacy: .public) hotkey \
            \(record.hotkey.displayName, privacy: .public)
            """
        )
        record.handler()
    }
}

private final class CarbonHotkeyRegistrar: HotkeyRegistering {
    private static let hotKeySignature = fourCharCode("WSHK")

    private var eventHandlerRef: EventHandlerRef?
    private var dispatcher: (@Sendable (UInt32) -> Void)?
    private var hotkeysByIdentifier: [UInt32: EventHotKeyRef] = [:]

    func installEventHandler(_ dispatcher: @escaping @Sendable (UInt32) -> Void) -> Result<Void, HotkeyRegistryError> {
        self.dispatcher = dispatcher

        guard eventHandlerRef == nil else {
            return .success(())
        }

        let eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, event, userData in
                guard let userData else { return noErr }
                let registrar = Unmanaged<CarbonHotkeyRegistrar>.fromOpaque(userData).takeUnretainedValue()
                registrar.handleEvent(event)
                return noErr
            },
            1,
            [eventSpec],
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )

        guard installStatus == noErr else {
            return .failure(
                HotkeyRegistryError(
                    reason: "The hotkey event handler could not be installed (Carbon status \(installStatus))."
                )
            )
        }

        return .success(())
    }

    func uninstallEventHandler() {
        hotkeysByIdentifier.keys.forEach(unregister(identifier:))
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        dispatcher = nil
    }

    func register(hotkey: GlobalHotkey, identifier: UInt32) -> Result<Void, HotkeyRegistryError> {
        unregister(identifier: identifier)

        var eventHotKeyRef: EventHotKeyRef?
        let carbonHotKeyID = EventHotKeyID(
            signature: Self.hotKeySignature,
            id: identifier
        )
        let registerStatus = RegisterEventHotKey(
            hotkey.keyCode,
            hotkey.carbonModifiers,
            carbonHotKeyID,
            GetEventDispatcherTarget(),
            0,
            &eventHotKeyRef
        )

        guard registerStatus == noErr, let eventHotKeyRef else {
            return .failure(
                HotkeyRegistryError(
                    reason: """
                    The hotkey \(hotkey.displayName) could not be registered \
                    (Carbon status \(registerStatus)).
                    """
                )
            )
        }

        hotkeysByIdentifier[identifier] = eventHotKeyRef
        return .success(())
    }

    func unregister(identifier: UInt32) {
        guard let eventHotKeyRef = hotkeysByIdentifier.removeValue(forKey: identifier) else { return }
        UnregisterEventHotKey(eventHotKeyRef)
    }

    private func handleEvent(_ event: EventRef?) {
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

        guard status == noErr, receivedHotKeyID.signature == Self.hotKeySignature else {
            return
        }

        dispatcher?(receivedHotKeyID.id)
    }
}

private func fourCharCode(_ value: String) -> OSType {
    value.utf8.reduce(0) { partialResult, scalar in
        (partialResult << 8) + OSType(scalar)
    }
}
