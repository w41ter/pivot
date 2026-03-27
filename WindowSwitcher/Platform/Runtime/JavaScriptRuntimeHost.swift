import Foundation
import JavaScriptCore

struct RuntimeHostLoadOptions: Equatable, Sendable {
    var forwardConsoleLogs: Bool
}

@MainActor
protocol JavaScriptRuntimeHosting: AnyObject {
    var isLoaded: Bool { get }
    var onRuntimeError: (@MainActor @Sendable (RuntimeLoadError) -> Void)? { get set }

    func loadScript(from path: String, options: RuntimeHostLoadOptions) throws
    func reloadScript(from path: String, options: RuntimeHostLoadOptions) throws
    func stop()
}

@MainActor
final class JavaScriptRuntimeHost: JavaScriptRuntimeHosting {
    private final class HotkeyTokenBox {
        var token: HotkeyRegistrationToken?
    }

    var onRuntimeError: (@MainActor @Sendable (RuntimeLoadError) -> Void)?
    var isLoaded: Bool { context != nil }

    private let hotkeyRegistry: HotkeyRegistryManaging
    private let windowMutationService: WindowMutating
    private let consoleLogger: @MainActor @Sendable (String) -> Void

    private var context: JSContext?
    private var hotkeyCallbacks: [HotkeyRegistrationToken: JSValue] = [:]
    private var lastReportedError: RuntimeLoadError?

    init(
        hotkeyRegistry: HotkeyRegistryManaging,
        windowMutationService: WindowMutating,
        consoleLogger: @escaping @MainActor @Sendable (String) -> Void = {
            AppLogger.runtime.info("\($0, privacy: .public)")
        }
    ) {
        self.hotkeyRegistry = hotkeyRegistry
        self.windowMutationService = windowMutationService
        self.consoleLogger = consoleLogger
    }

    func loadScript(from path: String, options: RuntimeHostLoadOptions) throws {
        stop()

        let resolvedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard resolvedPath.isEmpty == false else {
            throw RuntimeLoadError.missingScriptFilePath
        }
        guard FileManager.default.fileExists(atPath: resolvedPath) else {
            throw RuntimeLoadError.invalidScriptFilePath(resolvedPath)
        }

        let scriptSource: String
        do {
            scriptSource = try String(contentsOfFile: resolvedPath, encoding: .utf8)
        } catch {
            throw RuntimeLoadError.loadFailed(
                message: "Failed to read runtime script at \(resolvedPath): \(error.localizedDescription)"
            )
        }

        let jsContext = JSContext()
        guard let jsContext else {
            throw RuntimeLoadError.loadFailed(message: "Failed to create JavaScript runtime context.")
        }

        self.context = jsContext
        lastReportedError = nil
        installExceptionHandler(in: jsContext, scriptPath: resolvedPath)
        installConsoleAPI(in: jsContext, options: options)
        installHotkeyAPI(in: jsContext)
        installWindowAPI(in: jsContext)

        _ = jsContext.evaluateScript(scriptSource, withSourceURL: URL(fileURLWithPath: resolvedPath))
        if let error = lastReportedError {
            stop()
            throw error
        }
    }

    func reloadScript(from path: String, options: RuntimeHostLoadOptions) throws {
        stop()
        try loadScript(from: path, options: options)
    }

    func stop() {
        hotkeyRegistry.replaceRegistrations(in: .runtime, with: [])
        hotkeyCallbacks.removeAll()
        lastReportedError = nil
        context?.exception = nil
        context = nil
    }

    private func installExceptionHandler(in context: JSContext, scriptPath: String) {
        context.exceptionHandler = { [weak self] context, exception in
            guard let self, let exception else { return }
            let error = RuntimeLoadError.loadFailed(message: self.formatException(exception, scriptPath: scriptPath))
            self.lastReportedError = error
            self.reportRuntimeError(error)
        }
    }

    private func installConsoleAPI(in context: JSContext, options: RuntimeHostLoadOptions) {
        guard let console = JSValue(newObjectIn: context) else { return }
        let logBlock: @convention(block) (JSValue) -> Void = { [weak self] value in
            guard let self, options.forwardConsoleLogs else { return }
            self.consoleLogger(self.stringValue(from: value))
        }
        console.setObject(logBlock, forKeyedSubscript: "log" as NSString)
        context.setObject(console, forKeyedSubscript: "console" as NSString)
    }

    private func installHotkeyAPI(in context: JSContext) {
        guard
            let launcherNamespace = JSValue(newObjectIn: context),
            let hotkeyNamespace = JSValue(newObjectIn: context)
        else {
            return
        }

        let registerBlock: @convention(block) (String, JSValue) -> Bool = { [weak self, weak context] descriptor, callback in
            guard let self, let context else { return false }
            return self.registerHotkey(descriptor: descriptor, callback: callback, context: context)
        }

        hotkeyNamespace.setObject(registerBlock, forKeyedSubscript: "register" as NSString)
        launcherNamespace.setObject(hotkeyNamespace, forKeyedSubscript: "hotkey" as NSString)
        context.setObject(launcherNamespace, forKeyedSubscript: "launcher" as NSString)
    }

    private func installWindowAPI(in context: JSContext) {
        guard
            let launcherNamespace = context.objectForKeyedSubscript("launcher"),
            launcherNamespace.isUndefined == false,
            let windowNamespace = JSValue(newObjectIn: context)
        else {
            return
        }

        let moveBlock: @convention(block) (String) -> Void = { [weak self, weak context] direction in
            guard let self, let context else { return }
            self.invokeWindowMutation(in: context) {
                try self.windowMutationService.moveFocusedWindow(in: try self.parseDirection(direction))
            }
        }
        let maximizeBlock: @convention(block) () -> Void = { [weak self, weak context] in
            guard let self, let context else { return }
            self.invokeWindowMutation(in: context) {
                try self.windowMutationService.maximizeFocusedWindow()
            }
        }
        let restoreBlock: @convention(block) () -> Void = { [weak self, weak context] in
            guard let self, let context else { return }
            self.invokeWindowMutation(in: context) {
                try self.windowMutationService.restoreFocusedWindow()
            }
        }
        let toggleBlock: @convention(block) () -> Void = { [weak self, weak context] in
            guard let self, let context else { return }
            self.invokeWindowMutation(in: context) {
                try self.windowMutationService.toggleMaximizeFocusedWindow()
            }
        }

        windowNamespace.setObject(moveBlock, forKeyedSubscript: "moveFocusedToDisplay" as NSString)
        windowNamespace.setObject(maximizeBlock, forKeyedSubscript: "maximizeFocused" as NSString)
        windowNamespace.setObject(restoreBlock, forKeyedSubscript: "restoreFocused" as NSString)
        windowNamespace.setObject(toggleBlock, forKeyedSubscript: "toggleMaximizeFocused" as NSString)
        launcherNamespace.setObject(windowNamespace, forKeyedSubscript: "window" as NSString)
        context.setObject(launcherNamespace, forKeyedSubscript: "launcher" as NSString)
    }

    private func registerHotkey(descriptor: String, callback: JSValue, context: JSContext) -> Bool {
        do {
            guard callback.isObject, callback.isUndefined == false else {
                throw RuntimeLoadError.loadFailed(
                    message: "launcher.hotkey.register requires a JavaScript function callback."
                )
            }

            let hotkey = try parseHotkey(descriptor)
            let tokenBox = HotkeyTokenBox()
            let token = hotkeyRegistry.register(hotkey, namespace: .runtime) { [weak self] in
                guard let token = tokenBox.token else { return }
                self?.invokeHotkeyCallback(token: token)
            }
            tokenBox.token = token

            guard let registration = hotkeyRegistry.registration(for: token) else {
                throw RuntimeLoadError.loadFailed(
                    message: "Runtime hotkey registration did not produce a registration record."
                )
            }

            if let failureReason = registration.status.failureReason {
                hotkeyRegistry.unregister(token: token)
                throw RuntimeLoadError.loadFailed(
                    message: "Failed to register runtime hotkey \(registration.hotkey.displayName): \(failureReason)"
                )
            }

            hotkeyCallbacks[token] = callback
            return true
        } catch let error as RuntimeLoadError {
            setJavaScriptException(error.message, in: context)
            return false
        } catch {
            let runtimeError = RuntimeLoadError.loadFailed(message: error.localizedDescription)
            setJavaScriptException(runtimeError.message, in: context)
            return false
        }
    }

    private func invokeHotkeyCallback(token: HotkeyRegistrationToken) {
        guard let callback = hotkeyCallbacks[token] else { return }
        callback.call(withArguments: [])
    }

    private func invokeWindowMutation(in context: JSContext, operation: () throws -> Void) {
        do {
            try operation()
        } catch let error as RuntimeLoadError {
            setJavaScriptException(error.message, in: context)
        } catch {
            let runtimeError = RuntimeLoadError.loadFailed(message: formatWindowMutationError(error))
            setJavaScriptException(runtimeError.message, in: context)
        }
    }

    private func parseHotkey(_ descriptor: String) throws -> GlobalHotkey {
        let tokens = descriptor
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { $0.isEmpty == false }

        guard let keyToken = tokens.last, tokens.isEmpty == false else {
            throw RuntimeLoadError.loadFailed(message: "Runtime hotkey descriptor is empty.")
        }

        var modifiers: HotkeyModifiers = []
        for token in tokens.dropLast() {
            switch token {
            case "cmd", "command":
                modifiers.insert(.command)
            case "ctrl", "control":
                modifiers.insert(.control)
            case "alt", "option":
                modifiers.insert(.option)
            case "shift":
                modifiers.insert(.shift)
            default:
                throw RuntimeLoadError.loadFailed(message: "Unsupported runtime hotkey modifier: \(token)")
            }
        }

        guard let key = parseHotkeyKey(keyToken) else {
            throw RuntimeLoadError.loadFailed(message: "Unsupported runtime hotkey key: \(keyToken)")
        }

        return GlobalHotkey(key: key, modifiers: modifiers)
    }

    private func parseHotkeyKey(_ token: String) -> HotkeyKey? {
        switch token {
        case "space":
            return HotkeyKey.space
        case "0":
            return HotkeyKey.zero
        case "1":
            return HotkeyKey.one
        case "2":
            return HotkeyKey.two
        case "3":
            return HotkeyKey.three
        case "4":
            return HotkeyKey.four
        case "5":
            return HotkeyKey.five
        case "6":
            return HotkeyKey.six
        case "7":
            return HotkeyKey.seven
        case "8":
            return HotkeyKey.eight
        case "9":
            return HotkeyKey.nine
        default:
            guard token.count == 1, let scalar = token.unicodeScalars.first else {
                return nil
            }
            guard scalar.value <= 127, CharacterSet.letters.contains(scalar) else {
                return nil
            }
            return HotkeyKey(rawValue: String(token))
        }
    }

    private func parseDirection(_ rawDirection: String) throws -> DisplayDirection {
        switch rawDirection.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "left":
            .left
        case "right":
            .right
        case "up":
            .up
        case "down":
            .down
        default:
            throw RuntimeLoadError.loadFailed(
                message: "Unsupported display direction \(rawDirection). Expected left, right, up, or down."
            )
        }
    }

    private func formatWindowMutationError(_ error: Error) -> String {
        guard let mutationError = error as? AXWindowMutationError else {
            return error.localizedDescription
        }

        switch mutationError {
        case .accessibilityPermissionDenied:
            return "Accessibility permission is required before runtime window actions can run."
        case .focusedApplicationUnavailable:
            return "The focused application is unavailable."
        case .focusedWindowUnavailable:
            return "The focused window is unavailable."
        case .focusedWindowMissingFrame:
            return "The focused window does not expose a frame through Accessibility."
        case .focusedWindowNotOnKnownScreen:
            return "The focused window is not on a known display."
        case .noScreenInDirection(let direction):
            return "No display exists in the \(direction.rawValue) direction."
        case .unsupportedOperation(let reason):
            return reason
        case .noStoredRestoreFrame:
            return "No saved frame exists for restoring the focused window."
        }
    }

    private func stringValue(from value: JSValue) -> String {
        if value.isUndefined {
            return "undefined"
        }
        if value.isNull {
            return "null"
        }
        return value.toString()
    }

    private func setJavaScriptException(_ message: String, in context: JSContext) {
        context.exception = JSValue(newErrorFromMessage: message, in: context)
    }

    private func formatException(_ exception: JSValue, scriptPath: String?) -> String {
        let message = exception.objectForKeyedSubscript("message")?.toString() ?? exception.toString() ?? "Unknown JavaScript error"
        let line = exception.objectForKeyedSubscript("line")?.toInt32()
        let column = exception.objectForKeyedSubscript("column")?.toInt32()
        let source = scriptPath ?? exception.objectForKeyedSubscript("sourceURL")?.toString()
        let location = [source, line.map(String.init), column.map(String.init)]
            .compactMap { $0 }
            .joined(separator: ":")

        if location.isEmpty {
            return message
        }

        return "\(message) (\(location))"
    }

    private func reportRuntimeError(_ error: RuntimeLoadError) {
        AppLogger.runtime.error("\(error.message, privacy: .public)")
        onRuntimeError?(error)
    }
}
