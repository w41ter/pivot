import Combine
import Foundation

@MainActor
protocol RuntimeCoordinating: AnyObject, ObservableObject {
    var settings: RuntimeSettings { get }
    var status: RuntimeStatus { get }
    var scriptHotkeys: [ScriptHotkeyRegistration] { get }
    var recentLogText: String { get }

    func start()
    func stop()
    func reload()
    func applySettings(_ settings: RuntimeSettings)
    func clearRecentLogs()
}

@MainActor
final class RuntimeCoordinator: RuntimeCoordinating {
    @Published private(set) var settings: RuntimeSettings
    @Published private(set) var status: RuntimeStatus
    @Published private(set) var scriptHotkeys: [ScriptHotkeyRegistration] = []
    @Published private var recentLogLines: [String] = []

    private let hotkeyRegistry: HotkeyRegistryManaging
    private let runtimeHost: JavaScriptRuntimeHosting
    private var hasStarted = false
    private let maxRecentLogLines = 200

    var recentLogText: String {
        recentLogLines.joined(separator: "\n")
    }

    init(
        settings: RuntimeSettings,
        hotkeyRegistry: HotkeyRegistryManaging,
        runtimeHost: JavaScriptRuntimeHosting
    ) {
        self.settings = settings
        self.hotkeyRegistry = hotkeyRegistry
        self.runtimeHost = runtimeHost
        self.status = settings.isEnabled ? .stopped(scriptFilePath: settings.normalizedScriptFilePath) : .disabled
        self.runtimeHost.onRuntimeError = { [weak self] error in
            self?.handleRuntimeError(error)
        }
        self.runtimeHost.onLogMessage = { [weak self] line in
            self?.appendLogLine(line)
        }
        refreshScriptHotkeys()
    }

    func start() {
        guard hasStarted == false else { return }
        hasStarted = true
        hotkeyRegistry.start()
        bootstrapRuntimeIfNeeded()
    }

    func stop() {
        runtimeHost.stop()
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
            stopRuntimeHost()
            status = .failed(
                scriptFilePath: nil,
                error: .missingScriptFilePath
            )
            return
        }

        stopRuntimeHost()
        status = .loading(scriptFilePath: scriptFilePath)

        do {
            try runtimeHost.reloadScript(
                from: scriptFilePath,
                options: RuntimeHostLoadOptions(
                    forwardConsoleLogs: settings.showConsoleLogs
                )
            )
            refreshScriptHotkeys()
            status = .running(scriptFilePath: scriptFilePath)
        } catch let error as RuntimeLoadError {
            refreshScriptHotkeys()
            status = .failed(scriptFilePath: scriptFilePath, error: error)
        } catch {
            let runtimeError = RuntimeLoadError.loadFailed(message: error.localizedDescription)
            refreshScriptHotkeys()
            status = .failed(scriptFilePath: scriptFilePath, error: runtimeError)
        }
    }

    func applySettings(_ settings: RuntimeSettings) {
        let previousSettings = self.settings
        self.settings = settings

        guard settings.isEnabled else {
            stop()
            return
        }

        guard hasStarted else {
            reconcileStatus()
            return
        }

        if previousSettings.isEnabled == false {
            bootstrapRuntimeIfNeeded()
            return
        }

        if previousSettings.normalizedScriptFilePath != settings.normalizedScriptFilePath ||
            previousSettings.showConsoleLogs != settings.showConsoleLogs {
            if settings.autoReload, settings.normalizedScriptFilePath != nil {
                reload()
            } else {
                stopRuntimeHost()
                status = .stopped(scriptFilePath: settings.normalizedScriptFilePath)
            }
            return
        }

        reconcileStatus()
    }

    func clearRecentLogs() {
        recentLogLines.removeAll()
    }

    private func reconcileStatus() {
        guard settings.isEnabled else {
            status = .disabled
            refreshScriptHotkeys()
            return
        }

        if runtimeHost.isLoaded, let scriptFilePath = settings.normalizedScriptFilePath {
            status = .running(scriptFilePath: scriptFilePath)
        } else {
            status = .stopped(scriptFilePath: settings.normalizedScriptFilePath)
        }
        refreshScriptHotkeys()
    }

    private func bootstrapRuntimeIfNeeded() {
        guard settings.isEnabled else {
            reconcileStatus()
            return
        }

        guard settings.normalizedScriptFilePath != nil else {
            reconcileStatus()
            return
        }

        reload()
    }

    private func refreshScriptHotkeys() {
        scriptHotkeys = hotkeyRegistry.registrations(in: .runtime).map(ScriptHotkeyRegistration.init)
    }

    private func stopRuntimeHost() {
        runtimeHost.stop()
        hotkeyRegistry.replaceRegistrations(in: .runtime, with: [])
        refreshScriptHotkeys()
    }

    private func handleRuntimeError(_ error: RuntimeLoadError) {
        status = .failed(
            scriptFilePath: settings.normalizedScriptFilePath,
            error: error
        )
        refreshScriptHotkeys()
    }

    private func appendLogLine(_ line: String) {
        recentLogLines.append(line)
        if recentLogLines.count > maxRecentLogLines {
            recentLogLines.removeFirst(recentLogLines.count - maxRecentLogLines)
        }
    }
}
