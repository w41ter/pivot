import Combine
import Foundation

@MainActor
protocol LauncherViewModeling: ObservableObject {
    var isVisible: Bool { get }
    var inputText: String { get }
    var state: LauncherState { get }
    func onAppear()
    func present(windows: [WindowRecord]?, inputText: String, permissionState: AccessibilityStatus)
    func onInputChanged(_ text: String)
    func moveSelectionUp()
    func moveSelectionDown()
    func selectItem(at index: Int)
    func confirmSelection() async
    func dismiss()
    func updateWindows(_ windows: [WindowRecord]?)
    func handleTab()
}

@MainActor
final class LauncherViewModel: LauncherViewModeling {
    @Published private(set) var isVisible = false
    @Published private(set) var inputText: String
    @Published private(set) var state: LauncherState

    private let queryParser: QueryParsing
    private let searchUseCase: any SearchUsing
    private let permissionStatusProvider: () -> AccessibilityStatus
    private let permissionRequester: () -> Void
    private let settingsOpener: () -> Void
    private let runtimeOpener: () -> Void
    private let windowActivator: (WindowRecord) throws -> Void
    private let activationRecorder: (WindowID, String, Date) -> Void
    private let currentDate: () -> Date
    private let onDismissRequested: () -> Void
    private let commandSuggestionsProvider: (String) -> [CommandSuggestion]
    private let requestWindowsRefresh: () -> Void

    private var sharedAppStatus: SharedAppStatus
    private var windows: [WindowRecord]?
    private var isLoadingWindows = false

    init(
        windows: [WindowRecord]? = nil,
        initialInput: String = "",
        initialPermissionState: AccessibilityStatus = .notDetermined,
        initialSharedAppStatus: SharedAppStatus? = nil,
        queryParser: QueryParsing = QueryParser(),
        searchUseCase: any SearchUsing = SearchUseCase(),
        permissionStatusProvider: @escaping () -> AccessibilityStatus = { .authorized },
        permissionRequester: @escaping () -> Void = {},
        settingsOpener: @escaping () -> Void = {},
        runtimeOpener: @escaping () -> Void = {},
        windowActivator: @escaping (WindowRecord) throws -> Void = { _ in },
        activationRecorder: @escaping (WindowID, String, Date) -> Void = { _, _, _ in },
        currentDate: @escaping () -> Date = Date.init,
        onDismissRequested: @escaping () -> Void = {},
        requestWindowsRefresh: @escaping () -> Void = {},
        commandSuggestionsProvider: ((String) -> [CommandSuggestion])? = nil
    ) {
        self.windows = windows
        self.queryParser = queryParser
        self.searchUseCase = searchUseCase
        self.permissionStatusProvider = permissionStatusProvider
        self.permissionRequester = permissionRequester
        self.settingsOpener = settingsOpener
        self.runtimeOpener = runtimeOpener
        self.windowActivator = windowActivator
        self.activationRecorder = activationRecorder
        self.currentDate = currentDate
        self.onDismissRequested = onDismissRequested
        self.requestWindowsRefresh = requestWindowsRefresh
        self.commandSuggestionsProvider = commandSuggestionsProvider ?? Self.defaultCommandSuggestions(for:)
        self.sharedAppStatus = initialSharedAppStatus ?? SharedAppStatus(
            accessibilityStatus: initialPermissionState,
            hotkeyRegistrationStatus: .inactive(hotkey: .overlayToggle)
        )
        self.inputText = initialInput

        state = Self.makeState(
            inputText: initialInput,
            windows: windows,
            permissionState: initialPermissionState,
            appStatus: self.sharedAppStatus.appStatus,
            queryParser: queryParser,
            searchUseCase: searchUseCase,
            currentSelection: nil,
            messageOverride: nil,
            isLoading: false,
            commandSuggestionsProvider: self.commandSuggestionsProvider
        )
    }

    func onAppear() {
        let permissionState = permissionStatusProvider()

        if permissionState == .notDetermined {
            permissionRequester()
        }

        refreshState(inputText: inputText, permissionState: permissionStatusProvider(), messageOverride: nil)
    }

    func present(windows: [WindowRecord]?, inputText: String = "", permissionState: AccessibilityStatus) {
        AppLogger.ui.info(
            "Launcher view model presenting overlay with \(windows?.count ?? 0, privacy: .public) windows and permission status \(permissionState.displayName, privacy: .public)"
        )
        self.windows = windows
        isLoadingWindows = false
        refreshState(inputText: inputText, permissionState: permissionState, messageOverride: nil)
        setVisibility(true)
    }

    func onInputChanged(_ text: String) {
        guard isVisible else {
            AppLogger.ui.debug("Ignoring input change while launcher is hidden")
            return
        }

        refreshState(inputText: text, permissionState: permissionStatusProvider(), messageOverride: nil)
    }

    func moveSelectionUp() {
        guard state.items.isEmpty == false else { return }

        let currentIndex = state.selectedIndex ?? 0
        updateSelection((currentIndex - 1 + state.items.count) % state.items.count)
    }

    func moveSelectionDown() {
        guard state.items.isEmpty == false else { return }

        let currentIndex = state.selectedIndex ?? -1
        updateSelection((currentIndex + 1) % state.items.count)
    }

    func selectItem(at index: Int) {
        guard state.items.indices.contains(index) else { return }
        updateSelection(index)
    }

    func confirmSelection() async {
        let query = queryParser.parse(inputText)
        if query.opensSettings {
            dismiss()
            settingsOpener()
            return
        }

        if query.opensRuntime {
            dismiss()
            runtimeOpener()
            return
        }

        let permissionState = permissionStatusProvider()
        guard permissionState == .authorized else {
            if permissionState == .notDetermined {
                permissionRequester()
            }

            isLoadingWindows = false
            refreshState(inputText: inputText, permissionState: permissionStatusProvider(), messageOverride: nil)
            return
        }

        guard
            let selectedIndex = state.selectedIndex,
            state.items.indices.contains(selectedIndex)
        else {
            return
        }

        switch state.items[selectedIndex] {
        case let .command(command):
            apply(command: command)
        case let .window(result):
            do {
                try windowActivator(result.window)
                activationRecorder(
                    result.window.id,
                    SearchUseCase.queryFingerprint(for: queryParser.parse(inputText)),
                    currentDate()
                )
                dismiss()
            } catch {
                isLoadingWindows = false
                refreshState(
                    inputText: inputText,
                    permissionState: permissionState,
                    messageOverride: LauncherMessage(
                        kind: .error,
                        text: Self.activationErrorMessage(for: error, window: result.window)
                    )
                )
            }
        }
    }

    func dismiss() {
        AppLogger.ui.info("Launcher view model dismissing overlay")
        onDismissRequested()
        setVisibility(false)
        windows = nil
        isLoadingWindows = false
        refreshState(inputText: "", permissionState: permissionStatusProvider(), messageOverride: nil)
    }

    func updateWindows(_ windows: [WindowRecord]?) {
        self.windows = windows
        isLoadingWindows = false
        rebuildState(
            inputText: inputText,
            permissionState: permissionStatusProvider(),
            messageOverride: nil
        )
    }

    func handleTab() {
        guard isVisible else { return }

        if state.mode == .commandSuggestions,
           let selectedIndex = state.selectedIndex,
           state.items.indices.contains(selectedIndex),
           case let .command(command) = state.items[selectedIndex] {
            complete(command: command)
            return
        }

        moveSelectionDown()
    }

    func updateSharedAppStatus(_ sharedAppStatus: SharedAppStatus) {
        self.sharedAppStatus = sharedAppStatus
        refreshState(inputText: inputText, permissionState: permissionStatusProvider(), messageOverride: state.message)
    }

    private func apply(command: CommandSuggestion) {
        switch command.action {
        case .completeInput:
            complete(command: command)
        case .openSettings:
            dismiss()
            settingsOpener()
        case .openRuntime:
            dismiss()
            runtimeOpener()
        }
    }

    private func complete(command: CommandSuggestion) {
        refreshState(inputText: command.completion, permissionState: permissionStatusProvider(), messageOverride: nil)
    }

    private func updateSelection(_ selectedIndex: Int) {
        state = LauncherState(
            inputText: inputText,
            mode: state.mode,
            items: state.items,
            selectedIndex: selectedIndex,
            appStatus: state.appStatus,
            message: state.message,
            isLoading: state.isLoading
        )
    }

    private func setVisibility(
        _ isVisible: Bool,
        source: String = #function,
        fileID: StaticString = #fileID,
        line: UInt = #line
    ) {
        guard self.isVisible != isVisible else { return }

        AppLogger.ui.debug(
            "Launcher visibility set to \(isVisible) by \(Self.formatSource(source: source, fileID: fileID, line: line))"
        )
        self.isVisible = isVisible
    }

    private func rebuildState(
        inputText: String,
        permissionState: AccessibilityStatus,
        messageOverride: LauncherMessage?,
        source: String = #function,
        fileID: StaticString = #fileID,
        line: UInt = #line
    ) {
        AppLogger.ui.debug(
            "Launcher state rebuild requested by \(Self.formatSource(source: source, fileID: fileID, line: line), privacy: .public)"
        )
        state = Self.makeState(
            inputText: inputText,
            windows: windows,
            permissionState: permissionState,
            appStatus: sharedAppStatus.appStatus,
            queryParser: queryParser,
            searchUseCase: searchUseCase,
            currentSelection: state.selectedIndex,
            messageOverride: messageOverride,
            isLoading: isLoadingWindows,
            commandSuggestionsProvider: commandSuggestionsProvider
        )
    }

    private func refreshState(
        inputText: String,
        permissionState: AccessibilityStatus,
        messageOverride: LauncherMessage?
    ) {
        self.inputText = inputText

        if shouldRequestWindowsRefresh(for: inputText, permissionState: permissionState) {
            isLoadingWindows = true
            requestWindowsRefresh()
        }

        rebuildState(
            inputText: inputText,
            permissionState: permissionState,
            messageOverride: messageOverride
        )
    }

    private func shouldRequestWindowsRefresh(for inputText: String, permissionState: AccessibilityStatus) -> Bool {
        guard permissionState == .authorized else { return false }
        guard windows == nil else { return false }
        guard isLoadingWindows == false else { return false }
        return Self.isExplicitWinSearchInput(inputText)
    }

    private static func formatSource(source: String, fileID: StaticString, line: UInt) -> String {
        let filePath = String(describing: fileID)
        let fileName = filePath.split(separator: "/").last.map(String.init) ?? filePath
        return "\(fileName):\(line) \(source)"
    }

    private static func makeState(
        inputText: String,
        windows: [WindowRecord]?,
        permissionState: AccessibilityStatus,
        appStatus: AppStatus,
        queryParser: QueryParsing,
        searchUseCase: any SearchUsing,
        currentSelection: Int?,
        messageOverride: LauncherMessage?,
        isLoading: Bool,
        commandSuggestionsProvider: (String) -> [CommandSuggestion]
    ) -> LauncherState {
        if permissionState != .authorized {
            return LauncherState(
                inputText: inputText,
                mode: .unavailable,
                items: [],
                selectedIndex: nil,
                appStatus: appStatus,
                message: messageOverride ?? LauncherMessage(
                    kind: .unavailable,
                    text: permissionState.guidanceMessage
                ),
                isLoading: false
            )
        }

        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("/") && trimmed.hasPrefix(QueryCommand.win.rawValue) == false {
            let commands = commandSuggestionsProvider(trimmed).map(LauncherListItem.command)
            return LauncherState(
                inputText: inputText,
                mode: .commandSuggestions,
                items: commands,
                selectedIndex: adjustedSelectionIndex(current: currentSelection, count: commands.count),
                appStatus: appStatus,
                message: messageOverride ?? Self.commandMessage(for: trimmed, count: commands.count),
                isLoading: false
            )
        }

        guard Self.isExplicitWinSearchInput(inputText) else {
            return LauncherState(
                inputText: inputText,
                mode: .windowResults,
                items: [],
                selectedIndex: nil,
                appStatus: appStatus,
                message: messageOverride ?? Self.idleMessage(for: trimmed),
                isLoading: false
            )
        }

        let query = queryParser.parse(inputText)
        let loadedWindows = windows ?? []
        let results = searchUseCase.search(query: query, in: loadedWindows)
        let items = results.map(LauncherListItem.window)

        return LauncherState(
            inputText: inputText,
            mode: .windowResults,
            items: items,
            selectedIndex: adjustedSelectionIndex(current: currentSelection, count: items.count),
            appStatus: appStatus,
            message: messageOverride ?? Self.windowMessage(for: query, windows: windows, resultCount: results.count, isLoading: isLoading),
            isLoading: isLoading
        )
    }

    private static func adjustedSelectionIndex(current: Int?, count: Int) -> Int? {
        guard count > 0 else { return nil }

        guard let current else { return 0 }
        return min(max(current, 0), count - 1)
    }

    private static func windowMessage(
        for query: WindowQuery,
        windows: [WindowRecord]?,
        resultCount: Int,
        isLoading: Bool
    ) -> LauncherMessage? {
        if isLoading {
            return LauncherMessage(kind: .info, text: "Loading windows...")
        }

        if query.isValid == false {
            if case let .unknown(command) = query.command {
                return LauncherMessage(kind: .error, text: "Unknown command: \(command)")
            }

            return LauncherMessage(kind: .error, text: "Invalid command input.")
        }

        guard resultCount == 0 else { return nil }

        guard let windows else {
            return LauncherMessage(kind: .info, text: "Type /win to load windows.")
        }

        if windows.isEmpty {
            return LauncherMessage(
                kind: .emptyResults,
                text: "No switchable windows are available in the current snapshot."
            )
        }

        return LauncherMessage(
            kind: .emptyResults,
            text: "No switchable windows match the current input."
        )
    }

    private static func idleMessage(for input: String) -> LauncherMessage? {
        guard input.isEmpty == false else { return nil }
        return LauncherMessage(kind: .info, text: "Type /win to search windows.")
    }

    private static func commandMessage(for input: String, count: Int) -> LauncherMessage? {
        guard count == 0 else { return nil }
        return LauncherMessage(
            kind: .emptyResults,
            text: "No command suggestions match \(input)."
        )
    }

    private static func defaultCommandSuggestions(for input: String) -> [CommandSuggestion] {
        let catalog = [
            CommandSuggestion(
                id: "win",
                command: "/win",
                summary: "Switch back to window search mode.",
                completion: "/win ",
                action: .completeInput(replacement: "/win ")
            ),
            CommandSuggestion(
                id: "settings",
                command: "/settings",
                summary: "Open the settings window.",
                completion: "/settings",
                action: .openSettings
            ),
            CommandSuggestion(
                id: "runtime",
                command: "/runtime",
                summary: "Open the runtime configuration window.",
                completion: "/runtime",
                action: .openRuntime
            )
        ]

        let normalized = input.lowercased()
        return catalog.filter { suggestion in
            suggestion.command.lowercased().hasPrefix(normalized)
        }
    }

    private static func activationErrorMessage(for error: Error, window: WindowRecord) -> String {
        return "Activation failed for \(window.appName): \(String(describing: error))"
    }

    private static func isExplicitWinSearchInput(_ inputText: String) -> Bool {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("/") else { return false }

        let commandToken = trimmed
            .split(maxSplits: 1, whereSeparator: \.isWhitespace)
            .first
            .map(String.init) ?? trimmed

        return commandToken.lowercased() == QueryCommand.win.rawValue
    }
}
