import Foundation

protocol AppSearching {
    func evaluate(query: WindowQuery, apps: [AppRecord], history: UsageHistory) -> [AppSearchResult]
}

struct AppSearchEngine: AppSearching {
    private let indexBuilder: any AppSearchIndexBuilding

    init(indexBuilder: any AppSearchIndexBuilding = AppSearchIndexBuilder()) {
        self.indexBuilder = indexBuilder
    }

    func evaluate(query: WindowQuery, apps: [AppRecord], history: UsageHistory) -> [AppSearchResult] {
        guard query.command == .app, query.isValid else {
            return []
        }

        return apps
            .compactMap { app in
                let index = indexBuilder.build(for: app)
                guard matches(index, query: query) else {
                    return nil
                }

                let score = score(app: app, index: index, query: query, history: history)
                return AppSearchResult(app: app, score: score.score, matchReasons: score.matchReasons)
            }
            .sorted(by: compare)
    }

    private func matches(_ index: AppSearchIndex, query: WindowQuery) -> Bool {
        if let appFilter = SearchScorer.normalize(query.appName), index.appName.matches(appFilter) == false {
            return false
        }

        return query.terms
            .map(SearchScorer.normalize)
            .allSatisfy { term in
                guard let term else { return true }
                return index.appName.matches(term) || index.bundleID?.contains(term) == true
            }
    }

    private func score(app: AppRecord, index: AppSearchIndex, query: WindowQuery, history: UsageHistory) -> SearchScore {
        var score = 0.0
        var reasons: [MatchReason] = []

        if let appFilter = SearchScorer.normalize(query.appName) {
            let match = fieldMatch(query: appFilter, candidate: index.appName)
            score += match.score
            reasons.append(contentsOf: match.matchReasons)
        }

        for term in query.terms.compactMap(SearchScorer.normalize) where term.isEmpty == false {
            let match = fieldMatch(query: term, candidate: index.appName)
            if match.score > 0 {
                score += match.score
                reasons.append(contentsOf: match.matchReasons)
                reasons.append(.freeTextTerm(term))
                continue
            }

            if index.bundleID?.contains(term) == true {
                score += 10
                reasons.append(.appSubstring)
                reasons.append(.freeTextTerm(term))
            }
        }

        if let usage = history.windows[app.id.rawValue] {
            score += recentActivationBonus(for: usage)
            reasons.append(.recentlyActivated)
        }

        let fingerprint = SearchScorer.queryFingerprint(for: query)
        if history.queryPreferences[fingerprint] == app.id.rawValue {
            score += 20
            reasons.append(.preferredForQuery)
        }

        if app.isActive {
            score -= 4
            reasons.append(.activeAppPenalty)
        }

        return SearchScore(score: score, matchReasons: deduplicated(reasons))
    }

    private func fieldMatch(query: String, candidate: SearchableTextIndex) -> SearchScore {
        guard query.isEmpty == false, candidate.normalized.isEmpty == false else {
            return SearchScore(score: 0, matchReasons: [])
        }

        if candidate.normalized == query {
            return SearchScore(score: 60, matchReasons: [.appExact])
        }

        if candidate.normalized.hasPrefix(query) {
            return SearchScore(score: 32, matchReasons: [.appPrefix])
        }

        if candidate.normalized.contains(query) {
            return SearchScore(score: 16, matchReasons: [.appSubstring])
        }

        if let full = candidate.phonetic?.full {
            if full == query {
                return SearchScore(score: 28, matchReasons: [.appPhoneticFull])
            }

            if full.hasPrefix(query) {
                return SearchScore(score: 20, matchReasons: [.appPhoneticFull])
            }

            if full.contains(query) {
                return SearchScore(score: 12, matchReasons: [.appPhoneticFull])
            }
        }

        if let initials = candidate.phonetic?.initials {
            if initials == query {
                return SearchScore(score: 10, matchReasons: [.appPhoneticInitials])
            }

            if initials.hasPrefix(query) {
                return SearchScore(score: 8, matchReasons: [.appPhoneticInitials])
            }

            if initials.contains(query) {
                return SearchScore(score: 6, matchReasons: [.appPhoneticInitials])
            }
        }

        return SearchScore(score: 0, matchReasons: [])
    }

    private func recentActivationBonus(for usage: WindowUsageRecord) -> Double {
        let age = Date().timeIntervalSince(usage.lastActivatedAt)
        switch age {
        case ..<3600:
            return min(10, Double(usage.activationCount)) + 18
        case ..<86_400:
            return min(10, Double(usage.activationCount)) + 12
        case ..<604_800:
            return min(10, Double(usage.activationCount)) + 6
        default:
            return min(10, Double(usage.activationCount)) + 2
        }
    }

    private func deduplicated(_ reasons: [MatchReason]) -> [MatchReason] {
        var seen = Set<MatchReason>()
        return reasons.filter { seen.insert($0).inserted }
    }

    private func compare(lhs: AppSearchResult, rhs: AppSearchResult) -> Bool {
        if lhs.score != rhs.score {
            return lhs.score > rhs.score
        }

        if lhs.app.isActive != rhs.app.isActive {
            return lhs.app.isActive == false
        }

        if lhs.app.appName != rhs.app.appName {
            return lhs.app.appName.localizedCaseInsensitiveCompare(rhs.app.appName) == .orderedAscending
        }

        return lhs.app.id.rawValue < rhs.app.id.rawValue
    }
}