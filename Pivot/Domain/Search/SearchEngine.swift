import Foundation

protocol WindowSearching {
    func evaluate(query: WindowQuery, windows: [WindowRecord], history: UsageHistory) -> [WindowSearchResult]
}

struct SearchEngine: WindowSearching {
    private let scorer: any SearchScoring
    private let indexBuilder: any WindowSearchIndexBuilding

    init(
        scorer: any SearchScoring = SearchScorer(),
        indexBuilder: any WindowSearchIndexBuilding = WindowSearchIndexBuilder()
    ) {
        self.scorer = scorer
        self.indexBuilder = indexBuilder
    }

    func evaluate(query: WindowQuery, windows: [WindowRecord], history: UsageHistory) -> [WindowSearchResult] {
        guard query.isValid else {
            return []
        }

        return windows
            .compactMap { window in
                let index = indexBuilder.build(for: window)
                guard matches(index, query: query) else {
                    return nil
                }

                let score = scorer.score(window: window, index: index, query: query, history: history)
                return WindowSearchResult(window: window, score: score.score, matchReasons: score.matchReasons)
            }
            .sorted(by: compare)
    }

    private func matches(_ index: WindowSearchIndex, query: WindowQuery) -> Bool {
        guard matchesAppFilter(index, query: query),
              matchesTitleFilter(index, query: query),
              matchesScreenFilter(index, query: query),
              matchesTerms(index, query: query) else {
            return false
        }

        return true
    }

    private func matchesAppFilter(_ index: WindowSearchIndex, query: WindowQuery) -> Bool {
        guard let app = SearchScorer.normalize(query.appName) else {
            return true
        }

        return index.appName.matches(app)
    }

    private func matchesTitleFilter(_ index: WindowSearchIndex, query: WindowQuery) -> Bool {
        guard let title = SearchScorer.normalize(query.title) else {
            return true
        }

        return index.title.matches(title)
    }

    private func matchesScreenFilter(_ index: WindowSearchIndex, query: WindowQuery) -> Bool {
        guard let screenQuery = SearchScorer.normalize(query.screen) else {
            return true
        }

        if index.screenName?.contains(screenQuery) == true {
            return true
        }

        if index.screenIndex == screenQuery {
            return true
        }

        return false
    }

    private func matchesTerms(_ index: WindowSearchIndex, query: WindowQuery) -> Bool {
        return query.terms
            .map(SearchScorer.normalize)
            .allSatisfy { term in
                guard let term else {
                    return true
                }

                if index.searchableTerms.contains(where: { $0.matches(term) }) {
                    return true
                }

                if index.workingDirectory?.contains(term) == true {
                    return true
                }

                if index.screenName?.contains(term) == true {
                    return true
                }

                if index.screenIndex == term {
                    return true
                }

                return false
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
