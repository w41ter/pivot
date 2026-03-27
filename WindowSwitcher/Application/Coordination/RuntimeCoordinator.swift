import Combine
import Foundation

@MainActor
protocol RuntimeCoordinating: AnyObject, ObservableObject {
    var settings: RuntimeSettings { get }
    var status: RuntimeStatus { get }
    var scriptHotkeys: [ScriptHotkeyRegistration] { get }

    func start()
    func stop()
    func reload()
    func applySettings(_ settings: RuntimeSettings)
}

@MainActor
final class RuntimeCoordinator: RuntimeCoordinating {
    @Published private(set) var settings: RuntimeSettings
    @Published private(set) var status: RuntimeStatus
    @Published private(set) var scriptHotkeys: [ScriptHotkeyRegistration] = []

    private let hotkeyRegistry: HotkeyRegistryManaging
    private var hasStarted = false

    init(
        settings: RuntimeSettings,
        hotkeyRegistry: HotkeyRegistryManaging
    ) {
        self.settings = settings
        self.hotkeyRegistry = hotkeyRegistry
        self.status = settings.isEnabled ? .stopped(scriptFilePath: settings.normalizedScriptFilePath) : .disabled
        refreshScriptHotkeys()
    }

    func start() {
        guard hasStarted == false else { return }
        hasStarted = true
        hotkeyRegistry.start()
        reconcileStatus()
    }

    func stop() {
        hotkeyRegistry.replaceRegistrations(in: .runtime, with: [])
        refreshScriptHotkeys()

        if settings.isEnabled {
            status = .stopped(scriptFilePath: settings.normalizedScriptFilePath)
        } else {
            status = .disabled
        }
    }

    func reload() {
        guard settings.isEnabled else {
            stop()
            return
        }

        guard let scriptFilePath = settings.normalizedScriptFilePath else {
            hotkeyRegistry.replaceRegistrations(in: .runtime, with: [])
            refreshScriptHotkeys()
            status = .failed(
                scriptFilePath: nil,
                error: .missingScriptFilePath
            )
            return
        }

        hotkeyRegistry.replaceRegistrations(in: .runtime, with: [])
        refreshScriptHotkeys()
        status = .loading(scriptFilePath: scriptFilePath)

        // The JavaScript host is introduced in a later milestone. For now the
        // coordinator settles into a configured-but-stopped state after reload.
        status = .stopped(scriptFilePath: scriptFilePath)
    }

    func applySettings(_ settings: RuntimeSettings) {
        self.settings = settings

        guard settings.isEnabled else {
            stop()
            return
        }

        reconcileStatus()
    }

    private func reconcileStatus() {
        guard settings.isEnabled else {
            status = .disabled
            refreshScriptHotkeys()
            return
        }

        status = .stopped(scriptFilePath: settings.normalizedScriptFilePath)
        refreshScriptHotkeys()
    }

    private func refreshScriptHotkeys() {
        scriptHotkeys = hotkeyRegistry.registrations(in: .runtime).map(ScriptHotkeyRegistration.init)
    }
}
