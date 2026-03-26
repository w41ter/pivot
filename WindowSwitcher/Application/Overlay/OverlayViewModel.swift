import Combine
import Foundation

@MainActor
protocol OverlayViewModeling: ObservableObject {
    var state: OverlayViewState { get }
    func onAppear()
    func present(windows: [WindowRecord], queryText: String, permissionState: AccessibilityStatus)
    func onQueryChanged(_ text: String)
    func moveSelectionUp()
    func moveSelectionDown()
    func selectResult(at index: Int)
    func confirmSelection() async
    func dismiss()
    func updateWindows(_ windows: [WindowRecord])
}

@MainActor
final class OverlayViewModel: OverlayViewModeling {
    @Published private(set) var state: OverlayViewState {
        didSet {
            onStateChanged(state)
        }
    }

    private let queryParser: QueryParsing
    private let searchUseCase: any SearchUsing
    private let permissionStatusProvider: () -> AccessibilityStatus
    private let permissionRequester: () -> Void
    private let settingsOpener: () -> Void
    private let windowActivator: (WindowRecord) throws -> Void
    private let activationRecorder: (WindowID, String, Date) -> Void
    private let currentDate: () -> Date
    private let onDismissRequested: () -> Void
    private let onStateChanged: (OverlayViewState) -> Void

    private var windows: [WindowRecord]

    init(
        windows: [WindowRecord] = [],
        initialQuery: String = "",
        initialPermissionState: AccessibilityStatus = .notDetermined,
        queryParser: QueryParsing = QueryParser(),
        searchUseCase: any SearchUsing = SearchUseCase(),
        permissionStatusProvider: @escaping () -> AccessibilityStatus = { .authorized },
        permissionRequester: @escaping () -> Void = {},
        settingsOpener: @escaping () -> Void = {},
        windowActivator: @escaping (WindowRecord) throws -> Void = { _ in },
        activationRecorder: @escaping (WindowID, String, Date) -> Void = { _, _, _ in },
        currentDate: @escaping () -> Date = Date.init,
        onDismissRequested: @escaping () -> Void = {},
        onStateChanged: @escaping (OverlayViewState) -> Void = { _ in }
    ) {
        self.windows = windows
        self.queryParser = queryParser
        self.searchUseCase = searchUseCase
        self.permissionStatusProvider = permissionStatusProvider
        self.permissionRequester = permissionRequester
        self.settingsOpener = settingsOpener
        self.windowActivator = windowActivator
        self.activationRecorder = activationRecorder
        self.currentDate = currentDate
        self.onDismissRequested = onDismissRequested
        self.onStateChanged = onStateChanged

        let initialResults = initialPermissionState == .authorized
            ? searchUseCase.search(query: queryParser.parse(initialQuery), in: windows)
            : []

        state = OverlayViewState(
            isVisible: true,
            queryText: initialQuery,
            results: initialResults,
            selectedIndex: initialResults.isEmpty ? nil : 0,
            permissionState: initialPermissionState,
            errorMessage: nil,
            isLoading: false
        )
    }

    func onAppear() {
        let permissionState = permissionStatusProvider()

        if permissionState == .notDetermined {
            permissionRequester()
        }

        rebuildState(
            queryText: state.queryText,
            permissionState: permissionStatusProvider(),
            errorMessage: nil,
            isLoading: false
        )
    }

    func present(windows: [WindowRecord], queryText: String = "", permissionState: AccessibilityStatus) {
        self.windows = windows
        rebuildState(
            queryText: queryText,
            permissionState: permissionState,
            errorMessage: nil,
            isLoading: false
        )
    }

    func onQueryChanged(_ text: String) {
        rebuildState(
            queryText: text,
            permissionState: state.permissionState,
            errorMessage: nil,
            isLoading: false
        )
    }

    func moveSelectionUp() {
        guard state.results.isEmpty == false else { return }

        let currentIndex = state.selectedIndex ?? 0
        updateSelection((currentIndex - 1 + state.results.count) % state.results.count)
    }

    func moveSelectionDown() {
        guard state.results.isEmpty == false else { return }

        let currentIndex = state.selectedIndex ?? -1
        updateSelection((currentIndex + 1) % state.results.count)
    }

    func selectResult(at index: Int) {
        guard state.results.indices.contains(index) else { return }
        updateSelection(index)
    }

    func confirmSelection() async {
        let query = queryParser.parse(state.queryText)
        if query.opensSettings {
            settingsOpener()
            dismiss()
            return
        }

        let permissionState = permissionStatusProvider()
        guard permissionState == .authorized else {
            if permissionState == .notDetermined {
                permissionRequester()
            }

            rebuildState(
                queryText: state.queryText,
                permissionState: permissionStatusProvider(),
                errorMessage: nil,
                isLoading: false
            )
            return
        }

        guard
            let selectedIndex = state.selectedIndex,
            state.results.indices.contains(selectedIndex)
        else {
            dismiss()
            return
        }

        let selectedWindow = state.results[selectedIndex].window
        state = OverlayViewState(
            isVisible: state.isVisible,
            queryText: state.queryText,
            results: state.results,
            selectedIndex: selectedIndex,
            permissionState: permissionState,
            errorMessage: nil,
            isLoading: true
        )

        do {
            try windowActivator(selectedWindow)
            activationRecorder(
                selectedWindow.id,
                SearchUseCase.queryFingerprint(for: queryParser.parse(state.queryText)),
                currentDate()
            )
            dismiss()
        } catch {
            rebuildState(
                queryText: state.queryText,
                permissionState: permissionState,
                errorMessage: Self.activationErrorMessage(for: error, window: selectedWindow),
                isLoading: false
            )
        }
    }

    func dismiss() {
        onDismissRequested()
        state = .hidden
    }

    func updateWindows(_ windows: [WindowRecord]) {
        self.windows = windows
        rebuildState(
            queryText: state.queryText,
            permissionState: state.permissionState,
            errorMessage: nil,
            isLoading: false
        )
    }

    private func updateSelection(_ selectedIndex: Int) {
        state = OverlayViewState(
            isVisible: state.isVisible,
            queryText: state.queryText,
            results: state.results,
            selectedIndex: selectedIndex,
            permissionState: state.permissionState,
            errorMessage: state.errorMessage,
            isLoading: state.isLoading
        )
    }

    private func rebuildState(
        queryText: String,
        permissionState: AccessibilityStatus,
        errorMessage: String?,
        isLoading: Bool
    ) {
        let query = queryParser.parse(queryText)
        let results = permissionState == .authorized
            ? searchUseCase.search(query: query, in: windows)
            : []
        let selectedIndex = adjustedSelectionIndex(current: state.selectedIndex, count: results.count)
        let displayError: String?
        if query.opensSettings {
            displayError = "Press Return to open Settings."
        } else if query.isValid {
            displayError = errorMessage
        } else {
            displayError = "Only /win and /settings are supported."
        }

        state = OverlayViewState(
            isVisible: true,
            queryText: queryText,
            results: results,
            selectedIndex: selectedIndex,
            permissionState: permissionState,
            errorMessage: displayError,
            isLoading: isLoading
        )
    }

    private func adjustedSelectionIndex(current: Int?, count: Int) -> Int? {
        guard count > 0 else { return nil }

        guard let current else { return 0 }
        return min(max(current, 0), count - 1)
    }

    private static func activationErrorMessage(for error: Error, window: WindowRecord) -> String {
        if let activationError = error as? AXWindowActivationError {
            switch activationError {
            case .accessibilityPermissionDenied:
                return "Accessibility permission is required to activate \(window.appName)."
            case .appUnavailable:
                return "\(window.appName) is no longer running."
            case .windowUnavailable:
                return "The selected window is no longer available."
            case .cannotRestoreMinimizedWindow:
                return "The minimized window could not be restored."
            case .cannotRaiseWindow:
                return "The selected window could not be raised."
            }
        }

        return "Activation failed for \(window.appName): \(String(describing: error))"
    }
}
