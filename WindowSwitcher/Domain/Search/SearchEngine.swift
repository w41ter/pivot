import Foundation

protocol WindowSearching {
    func evaluate(query: WindowQuery, windows: [WindowRecord], history: UsageHistory) -> [WindowSearchResult]
}

struct SearchEngine: WindowSearching {
    private let scorer: any SearchScoring

    init(scorer: any SearchScoring = SearchScorer()) {
        self.scorer = scorer
    }

    func evaluate(query: WindowQuery, windows: [WindowRecord], history: UsageHistory) -> [WindowSearchResult] {
        guard query.isValid else {
            return []
        }

        return windows
            .filter { matches($0, query: query) }
            .map { window in
                let score = scorer.score(window: window, query: query, history: history)
                return WindowSearchResult(window: window, score: score.score, matchReasons: score.matchReasons)
            }
            .sorted(by: compare)
    }

    private func matches(_ window: WindowRecord, query: WindowQuery) -> Bool {
        guard matchesAppFilter(window, query: query),
              matchesTitleFilter(window, query: query),
              matchesScreenFilter(window, query: query),
              matchesTerms(window, query: query) else {
            return false
        }

        return true
    }

    private func matchesAppFilter(_ window: WindowRecord, query: WindowQuery) -> Bool {
        guard let app = SearchScorer.normalize(query.appName) else {
            return true
        }

        return SearchScorer.normalize(window.appName)?.contains(app) == true
    }

    private func matchesTitleFilter(_ window: WindowRecord, query: WindowQuery) -> Bool {
        guard let title = SearchScorer.normalize(query.title) else {
            return true
        }

        return SearchScorer.normalize(window.title)?.contains(title) == true
    }

    private func matchesScreenFilter(_ window: WindowRecord, query: WindowQuery) -> Bool {
        guard let screenQuery = SearchScorer.normalize(query.screen) else {
            return true
        }

        let screenName = SearchScorer.normalize(window.screen?.name)
        let screenIndex = window.screen.map { String($0.index) }

        if screenName?.contains(screenQuery) == true {
            return true
        }

        if screenIndex == screenQuery {
            return true
        }

        return false
    }

    private func matchesTerms(_ window: WindowRecord, query: WindowQuery) -> Bool {
        let searchableFields = [
            SearchScorer.normalize(window.appName),
            SearchScorer.normalize(window.title),
            SearchScorer.normalize(window.workingDirectory),
            SearchScorer.normalize(window.screen?.name),
            window.screen.map { String($0.index) }
        ].compactMap { $0 }

        return query.terms
            .map(SearchScorer.normalize)
            .allSatisfy { term in
                guard let term else {
                    return true
                }

                return searchableFields.contains { $0.contains(term) }
            }
    }

    private func compare(lhs: WindowSearchResult, rhs: WindowSearchResult) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }

        let lhsMinimized = lhs.window.isMinimized ? 1 : 0
        let rhsMinimized = rhs.window.isMinimized ? 1 : 0
        if lhsMinimized != rhsMinimized {
            return lhsMinimized < rhsMinimized
        }

        if lhs.window.appName != rhs.window.appName {
            return lhs.window.appName.localizedCaseInsensitiveCompare(rhs.window.appName) == .orderedAscending
        }

        if lhs.window.title != rhs.window.title {
            return lhs.window.title.localizedCaseInsensitiveCompare(rhs.window.title) == .orderedAscending
        }

        return lhs.window.id.rawValue < rhs.window.id.rawValue
    }
}
