import Foundation

protocol UsageHistoryStoring: AnyObject {
    func load() -> UsageHistory
    func recordActivation(windowID: WindowID, queryFingerprint: String, at date: Date)
}

protocol SearchUsing {
    func search(query: WindowQuery, in windows: [WindowRecord]) -> [WindowSearchResult]
    func searchApps(query: WindowQuery, in apps: [AppRecord]) -> [AppSearchResult]
}

final class SearchUseCase: SearchUsing {
    private let searchEngine: any WindowSearching
    private let appSearchEngine: any AppSearching
    private let historyStore: any UsageHistoryStoring

    init(
        searchEngine: any WindowSearching = SearchEngine(),
        appSearchEngine: any AppSearching = AppSearchEngine(),
        historyStore: any UsageHistoryStoring = InMemoryUsageHistoryStore()
    ) {
        self.searchEngine = searchEngine
        self.appSearchEngine = appSearchEngine
        self.historyStore = historyStore
    }

    func search(query: WindowQuery, in windows: [WindowRecord]) -> [WindowSearchResult] {
        let history = historyStore.load()
        return searchEngine.evaluate(query: query, windows: windows, history: history)
    }

    func searchApps(query: WindowQuery, in apps: [AppRecord]) -> [AppSearchResult] {
        let history = historyStore.load()
        return appSearchEngine.evaluate(query: query, apps: apps, history: history)
    }

    static func queryFingerprint(for query: WindowQuery) -> String {
        SearchScorer.queryFingerprint(for: query)
    }
}

final class InMemoryUsageHistoryStore: UsageHistoryStoring {
    private var history: UsageHistory

    init(history: UsageHistory = .empty) {
        self.history = history
    }

    func load() -> UsageHistory {
        history
    }

    func recordActivation(windowID: WindowID, queryFingerprint: String, at date: Date) {
        let key = windowID.rawValue
        let previousCount = history.windows[key]?.activationCount ?? 0
        history.windows[key] = WindowUsageRecord(
            windowID: key,
            activationCount: previousCount + 1,
            lastActivatedAt: date
        )
        history.queryPreferences[queryFingerprint] = key
    }
}
