import Combine
import Foundation

protocol SearchUsing {
    func search(query: WindowQuery, in windows: [WindowRecord]) -> [WindowSearchResult]
}

struct SearchUseCase: SearchUsing {
    func search(query: WindowQuery, in windows: [WindowRecord]) -> [WindowSearchResult] {
        guard query.isValid else {
            return []
        }

        return windows
            .compactMap { rank(window: $0, for: query) }
            .sorted(by: compareResults)
    }

    private func rank(window: WindowRecord, for query: WindowQuery) -> WindowSearchResult? {
        let appName = normalize(window.appName)
        let title = normalize(window.title)
        let workingDir = normalize(window.workingDirectory)
        let screenName = normalize(window.screen?.name)
        let screenIndex = window.screen.map { String($0.index) }

        var score = 0.0
        var reasons: [MatchReason] = []

        if let appFilter = normalizedFilter(query.app) {
            guard let appMatch = textMatch(for: appFilter, in: appName) else {
                return nil
            }

            score += appMatch.score
            reasons.append(appMatch.reason)
        }

        if let titleFilter = normalizedFilter(query.title) {
            guard let titleMatch = textMatch(for: titleFilter, in: title, exact: .titleExact, prefix: .titlePrefix, substring: .titleSubstring) else {
                return nil
            }

            score += titleMatch.score
            reasons.append(titleMatch.reason)
        }

        if let screenFilter = normalizedFilter(query.screen) {
            let screenMatch = screenMatch(for: screenFilter, screenName: screenName, screenIndex: screenIndex)
            guard let screenMatch else {
                return nil
            }

            score += screenMatch.score
            reasons.append(screenMatch.reason)
        }

        for term in query.terms.map(normalize).filter({ $0.isEmpty == false }) {
            guard termMatches(term, appName: appName, title: title, workingDir: workingDir, screenName: screenName, screenIndex: screenIndex) else {
                return nil
            }

            reasons.append(.freeTextTerm(term))

            if let appMatch = textMatch(for: term, in: appName) {
                score += appMatch.score
                reasons.append(appMatch.reason)
                continue
            }

            if let titleMatch = textMatch(for: term, in: title, exact: .titleExact, prefix: .titlePrefix, substring: .titleSubstring) {
                score += titleMatch.score
                reasons.append(titleMatch.reason)
                continue
            }

            if workingDir.isEmpty == false, workingDir.contains(term) {
                score += 20
                reasons.append(.workingDirSubstring)
                continue
            }

            if screenName.isEmpty == false, screenName == term {
                score += 15
                reasons.append(.screenExact)
                continue
            }

            if screenIndex == term {
                score += 12
                reasons.append(.screenIndex)
            }
        }

        if window.isMinimized {
            score -= 5
            reasons.append(.minimizedPenalty)
        }

        return WindowSearchResult(
            window: window,
            score: score,
            matchReasons: deduplicated(reasons)
        )
    }

    private func termMatches(
        _ term: String,
        appName: String,
        title: String,
        workingDir: String?,
        screenName: String?,
        screenIndex: String?
    ) -> Bool {
        appName.contains(term) ||
        title.contains(term) ||
        (workingDir?.contains(term) ?? false) ||
        (screenName?.contains(term) ?? false) ||
        screenIndex == term
    }

    private func screenMatch(for filter: String, screenName: String?, screenIndex: String?) -> (score: Double, reason: MatchReason)? {
        if screenName == filter {
            return (15, .screenExact)
        }

        if screenIndex == filter {
            return (12, .screenIndex)
        }

        return nil
    }

    private func textMatch(
        for query: String,
        in value: String,
        exact: MatchReason = .appExact,
        prefix: MatchReason = .appPrefix,
        substring: MatchReason = .appSubstring
    ) -> (score: Double, reason: MatchReason)? {
        if value == query {
            return (100, exact)
        }

        if value.hasPrefix(query) {
            return (70, prefix)
        }

        if value.contains(query) {
            return (45, substring)
        }

        return nil
    }

    private func normalize(_ value: String?) -> String {
        value?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
    }

    private func normalizedFilter(_ value: String?) -> String? {
        let normalized = normalize(value)
        return normalized.isEmpty ? nil : normalized
    }

    private func deduplicated(_ reasons: [MatchReason]) -> [MatchReason] {
        var seen = Set<MatchReason>()
        var result: [MatchReason] = []

        for reason in reasons where seen.insert(reason).inserted {
            result.append(reason)
        }

        return result
    }

    private func compareResults(_ lhs: WindowSearchResult, _ rhs: WindowSearchResult) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }

        let lhsApp = lhs.window.appName.localizedCaseInsensitiveCompare(rhs.window.appName)
        if lhsApp != .orderedSame {
            return lhsApp == .orderedAscending
        }

        let lhsTitle = lhs.window.title.localizedCaseInsensitiveCompare(rhs.window.title)
        if lhsTitle != .orderedSame {
            return lhsTitle == .orderedAscending
        }

        return lhs.window.id.rawValue < rhs.window.id.rawValue
    }
}

@MainActor
protocol OverlayViewModeling: ObservableObject {
    var state: OverlayViewState { get }
    func onAppear()
    func onQueryChanged(_ text: String)
    func moveSelectionUp()
    func moveSelectionDown()
    func confirmSelection() async
    func dismiss()
}

@MainActor
final class OverlayViewModel: OverlayViewModeling {
    @Published private(set) var state: OverlayViewState

    private let queryParser: QueryParsing
    private let searchUseCase: SearchUsing
    private let permissionStatusProvider: () -> AccessibilityStatus
    private let permissionRequester: () -> Void
    private let windowActivator: (WindowRecord) throws -> Void
    private let onDismissRequested: () -> Void

    private var windows: [WindowRecord]

    init(
        windows: [WindowRecord] = [],
        initialQuery: String = "",
        initialPermissionState: AccessibilityStatus = .notDetermined,
        queryParser: QueryParsing = QueryParser(),
        searchUseCase: SearchUsing = SearchUseCase(),
        permissionStatusProvider: @escaping () -> AccessibilityStatus = { .authorized },
        permissionRequester: @escaping () -> Void = {},
        windowActivator: @escaping (WindowRecord) throws -> Void = { _ in },
        onDismissRequested: @escaping () -> Void = {}
    ) {
        self.windows = windows
        self.queryParser = queryParser
        self.searchUseCase = searchUseCase
        self.permissionStatusProvider = permissionStatusProvider
        self.permissionRequester = permissionRequester
        self.windowActivator = windowActivator
        self.onDismissRequested = onDismissRequested

        let permissionState = initialPermissionState
        let initialResults = permissionState == .authorized
            ? searchUseCase.search(query: queryParser.parse(initialQuery), in: windows)
            : []

        self.state = OverlayViewState(
            isVisible: true,
            queryText: initialQuery,
            results: initialResults,
            selectedIndex: initialResults.isEmpty ? nil : 0,
            permissionState: permissionState,
            errorMessage: nil,
            isLoading: false
        )
    }

    func onAppear() {
        let permissionState = permissionStatusProvider()

        if permissionState == .notDetermined {
            permissionRequester()
        }

        rebuildState(queryText: state.queryText, permissionState: permissionStatusProvider(), errorMessage: nil, isLoading: false)
    }

    func onQueryChanged(_ text: String) {
        rebuildState(queryText: text, permissionState: state.permissionState, errorMessage: nil, isLoading: false)
    }

    func moveSelectionUp() {
        guard state.results.isEmpty == false else { return }

        let currentIndex = state.selectedIndex ?? 0
        let nextIndex = (currentIndex - 1 + state.results.count) % state.results.count
        state = OverlayViewState(
            isVisible: state.isVisible,
            queryText: state.queryText,
            results: state.results,
            selectedIndex: nextIndex,
            permissionState: state.permissionState,
            errorMessage: state.errorMessage,
            isLoading: state.isLoading
        )
    }

    func moveSelectionDown() {
        guard state.results.isEmpty == false else { return }

        let currentIndex = state.selectedIndex ?? -1
        let nextIndex = (currentIndex + 1) % state.results.count
        state = OverlayViewState(
            isVisible: state.isVisible,
            queryText: state.queryText,
            results: state.results,
            selectedIndex: nextIndex,
            permissionState: state.permissionState,
            errorMessage: state.errorMessage,
            isLoading: state.isLoading
        )
    }

    func confirmSelection() async {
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
        rebuildState(queryText: state.queryText, permissionState: state.permissionState, errorMessage: nil, isLoading: false)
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
        let displayError = query.isValid ? errorMessage : "Only the /win command is supported."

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
