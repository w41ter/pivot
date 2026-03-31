import AppKit
import Foundation
import JavaScriptCore

@MainActor
@objc private protocol JavaScriptWindowModuleExport: JSExport {
    func focusedWindow() -> JavaScriptWindowObject?
    func frontmostWindow() -> JavaScriptWindowObject?
}

@MainActor
@objc private protocol JavaScriptScreenModuleExport: JSExport {
    func mainScreen() -> JavaScriptScreenObject?
    func allScreens() -> [JavaScriptScreenObject]
}

@MainActor
@objc private protocol JavaScriptWindowObjectExport: JSExport {
    func id() -> String
    func frame() -> [String: Double]?
    func screen() -> JavaScriptScreenObject?
    func maximize()
    func restore()
    func toggleMaximize()
    func setFrame(_ rect: [String: Double])
    func setFrameInScreenBounds(_ rect: [String: Double])
    func moveToScreen(_ screen: JavaScriptScreenObject)
    func moveOneScreenEast()
    func moveOneScreenWest()
    func moveOneScreenNorth()
    func moveOneScreenSouth()
    func moveToUnit(_ rect: [String: Double])
}

@MainActor
@objc private protocol JavaScriptScreenObjectExport: JSExport {
    func id() -> String
    func name() -> String
    func frame() -> [String: Double]
    func fullFrame() -> [String: Double]
    func toEast() -> JavaScriptScreenObject?
    func toWest() -> JavaScriptScreenObject?
    func toNorth() -> JavaScriptScreenObject?
    func toSouth() -> JavaScriptScreenObject?
    func toUnitRect(_ rect: [String: Double]) -> [String: Double]?
    func fromUnitRect(_ rect: [String: Double]) -> [String: Double]?
}

@MainActor
private final class JavaScriptWindowModule: NSObject, JavaScriptWindowModuleExport {
    private unowned let host: JavaScriptRuntimeHost
    private let context: JSContext

    init(host: JavaScriptRuntimeHost, context: JSContext) {
        self.host = host
        self.context = context
    }

    func focusedWindow() -> JavaScriptWindowObject? {
        host.resolveWindowObject(operationName: "window.focusedWindow", in: context) {
            try host.windowModel.focusedWindowObject()
        }
    }

    func frontmostWindow() -> JavaScriptWindowObject? {
        host.resolveWindowObject(operationName: "window.frontmostWindow", in: context) {
            try host.windowModel.frontmostWindowObject()
        }
    }
}

@MainActor
private final class JavaScriptScreenModule: NSObject, JavaScriptScreenModuleExport {
    private unowned let host: JavaScriptRuntimeHost
    private let context: JSContext

    init(host: JavaScriptRuntimeHost, context: JSContext) {
        self.host = host
        self.context = context
    }

    func mainScreen() -> JavaScriptScreenObject? {
        host.resolveScreenObject(operationName: "screen.mainScreen", in: context) {
            host.windowModel.mainScreenObject()
        }
    }

    func allScreens() -> [JavaScriptScreenObject] {
        host.windowModel.screenObjects().map { JavaScriptScreenObject(screen: $0, host: host, context: context) }
    }
}

@MainActor
private final class JavaScriptWindowObject: NSObject, JavaScriptWindowObjectExport {
    fileprivate let window: any WindowScripting
    private unowned let host: JavaScriptRuntimeHost
    private let context: JSContext

    init(window: any WindowScripting, host: JavaScriptRuntimeHost, context: JSContext) {
        self.window = window
        self.host = host
        self.context = context
    }

    func id() -> String {
        window.id
    }

    func frame() -> [String: Double]? {
        do {
            return host.rectDictionary(from: try window.frame())
        } catch {
            host.handleWindowModelError(error, operationName: "window.frame", in: context)
            return nil
        }
    }

    func screen() -> JavaScriptScreenObject? {
        host.resolveScreenObject(operationName: "window.screen", in: context) {
            try window.screen()
        }
    }

    func maximize() {
        host.invokeWindowMutation(operationName: "window.maximize", in: context) {
            try window.maximize()
        }
    }

    func restore() {
        host.invokeWindowMutation(operationName: "window.restore", in: context) {
            try window.restore()
        }
    }

    func toggleMaximize() {
        host.invokeWindowMutation(operationName: "window.toggleMaximize", in: context) {
            try window.toggleMaximize()
        }
    }

    func setFrame(_ rect: [String: Double]) {
        guard let frame = host.rect(from: rect) else {
            host.handleJavaScriptInvocationFailure(
                "window.setFrame expects a rect object with x, y, w, and h numbers.",
                code: "invalid_argument",
                operation: "window.setFrame",
                in: context
            )
            return
        }

        host.invokeWindowMutation(operationName: "window.setFrame", in: context) {
            try window.setFrame(frame)
        }
    }

    func setFrameInScreenBounds(_ rect: [String: Double]) {
        guard let frame = host.rect(from: rect) else {
            host.handleJavaScriptInvocationFailure(
                "window.setFrameInScreenBounds expects a rect object with x, y, w, and h numbers.",
                code: "invalid_argument",
                operation: "window.setFrameInScreenBounds",
                in: context
            )
            return
        }

        host.invokeWindowMutation(operationName: "window.setFrameInScreenBounds", in: context) {
            try window.setFrameInScreenBounds(frame)
        }
    }

    func moveToScreen(_ screen: JavaScriptScreenObject) {
        host.invokeWindowMutation(operationName: "window.moveToScreen", in: context) {
            try window.moveToScreen(screen.screen)
        }
    }

    func moveOneScreenEast() {
        host.invokeWindowMutation(operationName: "window.moveOneScreenEast", in: context) {
            try window.moveOneScreen(in: .right)
        }
    }

    func moveOneScreenWest() {
        host.invokeWindowMutation(operationName: "window.moveOneScreenWest", in: context) {
            try window.moveOneScreen(in: .left)
        }
    }

    func moveOneScreenNorth() {
        host.invokeWindowMutation(operationName: "window.moveOneScreenNorth", in: context) {
            try window.moveOneScreen(in: .up)
        }
    }

    func moveOneScreenSouth() {
        host.invokeWindowMutation(operationName: "window.moveOneScreenSouth", in: context) {
            try window.moveOneScreen(in: .down)
        }
    }

    func moveToUnit(_ rect: [String: Double]) {
        guard let unitRect = host.rect(from: rect) else {
            host.handleJavaScriptInvocationFailure(
                "window.moveToUnit expects a rect object with x, y, w, and h numbers.",
                code: "invalid_argument",
                operation: "window.moveToUnit",
                in: context
            )
            return
        }

        host.invokeWindowMutation(operationName: "window.moveToUnit", in: context) {
            try window.moveToUnit(unitRect, on: nil)
        }
    }
}

@MainActor
private final class JavaScriptScreenObject: NSObject, JavaScriptScreenObjectExport {
    fileprivate let screen: any ScreenScripting
    private unowned let host: JavaScriptRuntimeHost
    private let context: JSContext

    init(screen: any ScreenScripting, host: JavaScriptRuntimeHost, context: JSContext) {
        self.screen = screen
        self.host = host
        self.context = context
    }

    func id() -> String {
        screen.id
    }

    func name() -> String {
        screen.name
    }

    func frame() -> [String: Double] {
        host.rectDictionary(from: screen.frame())
    }

    func fullFrame() -> [String: Double] {
        host.rectDictionary(from: screen.fullFrame())
    }

    func toEast() -> JavaScriptScreenObject? {
        host.resolveScreenObject(operationName: "screen.toEast", in: context) {
            screen.neighboringScreen(in: .right, from: nil, strict: false)
        }
    }

    func toWest() -> JavaScriptScreenObject? {
        host.resolveScreenObject(operationName: "screen.toWest", in: context) {
            screen.neighboringScreen(in: .left, from: nil, strict: false)
        }
    }

    func toNorth() -> JavaScriptScreenObject? {
        host.resolveScreenObject(operationName: "screen.toNorth", in: context) {
            screen.neighboringScreen(in: .up, from: nil, strict: false)
        }
    }

    func toSouth() -> JavaScriptScreenObject? {
        host.resolveScreenObject(operationName: "screen.toSouth", in: context) {
            screen.neighboringScreen(in: .down, from: nil, strict: false)
        }
    }

    func toUnitRect(_ rect: [String: Double]) -> [String: Double]? {
        guard let frame = host.rect(from: rect) else {
            host.handleJavaScriptInvocationFailure(
                "screen.toUnitRect expects a rect object with x, y, w, and h numbers.",
                code: "invalid_argument",
                operation: "screen.toUnitRect",
                in: context
            )
            return nil
        }

        return host.rectDictionary(from: screen.toUnitRect(frame))
    }

    func fromUnitRect(_ rect: [String: Double]) -> [String: Double]? {
        guard let unitRect = host.rect(from: rect) else {
            host.handleJavaScriptInvocationFailure(
                "screen.fromUnitRect expects a rect object with x, y, w, and h numbers.",
                code: "invalid_argument",
                operation: "screen.fromUnitRect",
                in: context
            )
            return nil
        }

        return host.rectDictionary(from: screen.fromUnitRect(unitRect))
    }
}

struct RuntimeHostLoadOptions: Equatable, Sendable {
    var forwardConsoleLogs: Bool
}

@MainActor
protocol JavaScriptRuntimeHosting: AnyObject {
    var isLoaded: Bool { get }
    var onRuntimeError: (@MainActor @Sendable (RuntimeLoadError) -> Void)? { get set }
    var onLogMessage: (@MainActor @Sendable (String) -> Void)? { get set }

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
    var onLogMessage: (@MainActor @Sendable (String) -> Void)?
    var isLoaded: Bool { context != nil }

    private let hotkeyRegistry: HotkeyRegistryManaging
    fileprivate let windowModel: WindowModeling
    private let consoleLogger: @MainActor @Sendable (String) -> Void

    private var context: JSContext?
    private var hotkeyCallbacks: [HotkeyRegistrationToken: JSValue] = [:]
    private var lastReportedError: RuntimeLoadError?
    private var runtimeErrorHandler: JSValue?
    private var isDispatchingRuntimeError = false

    init(
        hotkeyRegistry: HotkeyRegistryManaging,
        windowModel: WindowModeling,
        consoleLogger: @escaping @MainActor @Sendable (String) -> Void = {
            AppLogger.runtime.info("\($0, privacy: .public)")
        }
    ) {
        self.hotkeyRegistry = hotkeyRegistry
        self.windowModel = windowModel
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
        installRuntimeAPI(in: jsContext)
        installConsoleAPI(in: jsContext, options: options)
        installSystemAPI(in: jsContext)
        installHotkeyAPI(in: jsContext)
        installWindowAPI(in: jsContext)
        installScreenAPI(in: jsContext)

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
        runtimeErrorHandler = nil
        isDispatchingRuntimeError = false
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
            self.emitLogLine(self.stringValue(from: value))
        }
        console.setObject(logBlock, forKeyedSubscript: "log" as NSString)
        context.setObject(console, forKeyedSubscript: "console" as NSString)
    }

    private func installRuntimeAPI(in context: JSContext) {
        guard
            let launcherNamespace = launcherNamespace(in: context),
            let runtimeNamespace = JSValue(newObjectIn: context)
        else {
            return
        }

        let onErrorBlock: @convention(block) (JSValue) -> Void = { [weak self, weak context] callback in
            guard let self, let context else { return }
            if callback.isNull || callback.isUndefined {
                self.runtimeErrorHandler = nil
                return
            }
            guard callback.isObject else {
                self.handleJavaScriptInvocationFailure(
                    "launcher.runtime.onError requires a JavaScript function callback.",
                    code: "invalid_argument",
                    operation: "runtime.onError",
                    in: context
                )
                return
            }
            self.runtimeErrorHandler = callback
        }

        runtimeNamespace.setObject(onErrorBlock, forKeyedSubscript: "onError" as NSString)
        launcherNamespace.setObject(runtimeNamespace, forKeyedSubscript: "runtime" as NSString)
    }

    private func installSystemAPI(in context: JSContext) {
        guard
            let launcherNamespace = launcherNamespace(in: context),
            let systemNamespace = JSValue(newObjectIn: context)
        else {
            return
        }

        let playAlertSoundBlock: @convention(block) () -> Bool = {
            NSSound.beep()
            return true
        }

        systemNamespace.setObject(playAlertSoundBlock, forKeyedSubscript: "playAlertSound" as NSString)
        launcherNamespace.setObject(systemNamespace, forKeyedSubscript: "system" as NSString)
    }

    private func installHotkeyAPI(in context: JSContext) {
        guard
            let launcherNamespace = launcherNamespace(in: context),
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
    }

    private func installWindowAPI(in context: JSContext) {
        guard
            let launcherNamespace = context.objectForKeyedSubscript("launcher"),
            launcherNamespace.isUndefined == false
        else {
            return
        }

        launcherNamespace.setObject(
            JavaScriptWindowModule(host: self, context: context),
            forKeyedSubscript: "window" as NSString
        )
    }

    private func installScreenAPI(in context: JSContext) {
        guard
            let launcherNamespace = context.objectForKeyedSubscript("launcher"),
            launcherNamespace.isUndefined == false
        else {
            return
        }

        launcherNamespace.setObject(
            JavaScriptScreenModule(host: self, context: context),
            forKeyedSubscript: "screen" as NSString
        )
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
            handleJavaScriptInvocationFailure(
                error.message,
                code: "invalid_argument",
                operation: "hotkey.register",
                in: context
            )
            return false
        } catch {
            handleJavaScriptInvocationFailure(
                error.localizedDescription,
                code: "runtime_error",
                operation: "hotkey.register",
                in: context
            )
            return false
        }
    }

    private func invokeHotkeyCallback(token: HotkeyRegistrationToken) {
        guard let callback = hotkeyCallbacks[token] else { return }
        callback.call(withArguments: [])
    }

    fileprivate func invokeWindowMutation(
        operationName: String,
        in context: JSContext,
        operation: () throws -> Void
    ) {
        do {
            try operation()
        } catch let error as RuntimeLoadError {
            handleJavaScriptInvocationFailure(
                error.message,
                code: "invalid_argument",
                operation: operationName,
                in: context
            )
        } catch {
            handleJavaScriptInvocationFailure(
                formatWindowMutationError(error),
                code: errorCode(for: error),
                operation: operationName,
                in: context
            )
        }
    }

    fileprivate func resolveWindowObject(
        operationName: String,
        in context: JSContext,
        operation: () throws -> (any WindowScripting)?
    ) -> JavaScriptWindowObject? {
        do {
            guard let window = try operation() else {
                return nil
            }
            return JavaScriptWindowObject(window: window, host: self, context: context)
        } catch {
            handleWindowModelError(error, operationName: operationName, in: context)
            return nil
        }
    }

    fileprivate func resolveScreenObject(
        operationName: String,
        in context: JSContext,
        operation: () throws -> (any ScreenScripting)?
    ) -> JavaScriptScreenObject? {
        do {
            guard let screen = try operation() else {
                return nil
            }
            return JavaScriptScreenObject(screen: screen, host: self, context: context)
        } catch {
            handleWindowModelError(error, operationName: operationName, in: context)
            return nil
        }
    }

    fileprivate func handleWindowModelError(_ error: Error, operationName: String, in context: JSContext) {
        if let error = error as? RuntimeLoadError {
            handleJavaScriptInvocationFailure(
                error.message,
                code: "invalid_argument",
                operation: operationName,
                in: context
            )
            return
        }

        handleJavaScriptInvocationFailure(
            formatWindowMutationError(error),
            code: errorCode(for: error),
            operation: operationName,
            in: context
        )
    }

    fileprivate func rectDictionary(from rect: CGRect) -> [String: Double] {
        [
            "x": rect.minX,
            "y": rect.minY,
            "w": rect.width,
            "h": rect.height
        ]
    }

    fileprivate func rect(from dictionary: [String: Double]) -> CGRect? {
        guard
            let x = dictionary["x"],
            let y = dictionary["y"],
            let width = dictionary["w"],
            let height = dictionary["h"]
        else {
            return nil
        }

        return CGRect(x: x, y: y, width: width, height: height)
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
        case "up":
            return HotkeyKey.up
        case "down":
            return HotkeyKey.down
        case "left":
            return HotkeyKey.left
        case "right":
            return HotkeyKey.right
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

    fileprivate func formatWindowMutationError(_ error: Error) -> String {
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

    fileprivate func handleJavaScriptInvocationFailure(
        _ message: String,
        code: String,
        operation: String,
        in context: JSContext
    ) {
        emitLogLine("[error] \(operation): \(message)")
        notifyJavaScriptErrorHandler(message: message, code: code, operation: operation, in: context)
        setJavaScriptException(message, in: context)
    }

    private func notifyJavaScriptErrorHandler(
        message: String,
        code: String,
        operation: String,
        in context: JSContext
    ) {
        guard let runtimeErrorHandler, isDispatchingRuntimeError == false else { return }
        guard let errorObject = makeRuntimeErrorObject(message: message, code: code, operation: operation, in: context) else {
            return
        }

        isDispatchingRuntimeError = true
        let previousException = context.exception
        context.exception = nil
        runtimeErrorHandler.call(withArguments: [errorObject])

        if let callbackException = context.exception {
            emitLogLine("[error] runtime.onError: \(formatException(callbackException, scriptPath: nil))")
        }

        context.exception = previousException
        isDispatchingRuntimeError = false
    }

    private func makeRuntimeErrorObject(
        message: String,
        code: String,
        operation: String,
        in context: JSContext
    ) -> JSValue? {
        guard let errorObject = JSValue(newObjectIn: context) else { return nil }
        errorObject.setObject(message, forKeyedSubscript: "message" as NSString)
        errorObject.setObject(code, forKeyedSubscript: "code" as NSString)
        errorObject.setObject(operation, forKeyedSubscript: "operation" as NSString)
        return errorObject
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
        emitLogLine("[fatal] \(error.message)")
        AppLogger.runtime.error("\(error.message, privacy: .public)")
        onRuntimeError?(error)
    }

    private func launcherNamespace(in context: JSContext) -> JSValue? {
        if let launcherNamespace = context.objectForKeyedSubscript("launcher"),
            launcherNamespace.isUndefined == false {
            return launcherNamespace
        }

        guard let launcherNamespace = JSValue(newObjectIn: context) else {
            return nil
        }
        context.setObject(launcherNamespace, forKeyedSubscript: "launcher" as NSString)
        return launcherNamespace
    }

    private func emitLogLine(_ line: String) {
        consoleLogger(line)
        onLogMessage?(line)
    }

    fileprivate func errorCode(for error: Error) -> String {
        guard let mutationError = error as? AXWindowMutationError else {
            return "runtime_error"
        }

        switch mutationError {
        case .accessibilityPermissionDenied:
            return "accessibility_permission_denied"
        case .focusedApplicationUnavailable:
            return "focused_application_unavailable"
        case .focusedWindowUnavailable:
            return "focused_window_unavailable"
        case .focusedWindowMissingFrame:
            return "focused_window_missing_frame"
        case .focusedWindowNotOnKnownScreen:
            return "focused_window_not_on_known_screen"
        case .noScreenInDirection:
            return "no_screen_in_direction"
        case .unsupportedOperation:
            return "unsupported_operation"
        case .noStoredRestoreFrame:
            return "no_stored_restore_frame"
        }
    }
}
