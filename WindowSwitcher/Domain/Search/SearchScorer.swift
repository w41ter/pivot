import Foundation

struct SearchScore: Equatable {
    let score: Double
    let matchReasons: [MatchReason]
}

protocol SearchScoring {
    func score(window: WindowRecord, query: WindowQuery, history: UsageHistory) -> SearchScore
}

struct SearchScorer: SearchScoring {
    private let currentDate: () -> Date

    init(currentDate: @escaping () -> Date = Date.init) {
        self.currentDate = currentDate
    }

    func score(window: WindowRecord, query: WindowQuery, history: UsageHistory) -> SearchScore {
        let normalizedQueryTerms = query.terms.compactMap(Self.normalize)
        let normalizedAppFilter = Self.normalize(query.appName)
        let normalizedTitleFilter = Self.normalize(query.title)
        let normalizedWorkingDir = Self.normalize(window.workingDirectory)
        let normalizedScreenFilter = Self.normalize(query.screen)

        var score = 0.0
        var reasons: [MatchReason] = []

        if let appFilter = normalizedAppFilter {
            let appMatch = fieldMatch(query: appFilter, candidate: Self.normalize(window.appName))
            score += appMatch.score
            reasons.append(contentsOf: appMatch.matchReasons)
        }

        if let titleFilter = normalizedTitleFilter {
            let titleMatch = fieldMatch(query: titleFilter, candidate: Self.normalize(window.title), exact: .titleExact, prefix: .titlePrefix, substring: .titleSubstring)
            score += titleMatch.score
            reasons.append(contentsOf: titleMatch.matchReasons)
        }

        for term in normalizedQueryTerms where term.isEmpty == false {
            let termScore = scoreForFreeTextTerm(term, window: window, normalizedWorkingDir: normalizedWorkingDir)
            score += termScore.score
            reasons.append(contentsOf: termScore.matchReasons)
        }

        if let screenFilter = normalizedScreenFilter {
            let screenMatch = scoreForScreenFilter(screenFilter, window: window)
            score += screenMatch.score
            reasons.append(contentsOf: screenMatch.matchReasons)
        }

        if let usage = history.windows[window.id.rawValue] {
            score += recentActivationBonus(for: usage)
            reasons.append(.recentlyActivated)
        }

        let fingerprint = Self.queryFingerprint(for: query)
        if history.queryPreferences[fingerprint] == window.id.rawValue {
            score += 20
            reasons.append(.preferredForQuery)
        }

        if window.isMinimized {
            score -= 8
            reasons.append(.minimizedPenalty)
        }

        return SearchScore(score: score, matchReasons: deduplicated(reasons))
    }

    private func scoreForScreenFilter(_ filter: String, window: WindowRecord) -> SearchScore {
        let screenName = Self.normalize(window.screen?.name)
        let screenIndex = window.screen.map { String($0.index) }

        if screenIndex == filter {
            return SearchScore(score: 14, matchReasons: [.screenIndex])
        }

        guard let screenName else {
            return SearchScore(score: 0, matchReasons: [])
        }

        if screenName == filter {
            return SearchScore(score: 18, matchReasons: [.screenExact])
        }

        if screenName.contains(filter) {
            return SearchScore(score: 10, matchReasons: [.screenExact])
        }

        return SearchScore(score: 0, matchReasons: [])
    }

    private func scoreForFreeTextTerm(_ term: String, window: WindowRecord, normalizedWorkingDir: String?) -> SearchScore {
        var score = 0.0
        var reasons: [MatchReason] = []
        let normalizedApp = Self.normalize(window.appName)
        let normalizedTitle = Self.normalize(window.title)

        let appMatch = fieldMatch(query: term, candidate: normalizedApp)
        if appMatch.score > 0 {
            score += appMatch.score
            reasons.append(contentsOf: appMatch.matchReasons)
            reasons.append(.freeTextTerm(term))
        }

        let titleMatch = fieldMatch(query: term, candidate: normalizedTitle, exact: .titleExact, prefix: .titlePrefix, substring: .titleSubstring)
        if titleMatch.score > 0 {
            score += titleMatch.score
            reasons.append(contentsOf: titleMatch.matchReasons)
            reasons.append(.freeTextTerm(term))
        }

        if let workingDir = normalizedWorkingDir, workingDir.contains(term) {
            score += 6
            reasons.append(.workingDirSubstring)
            reasons.append(.freeTextTerm(term))
        }

        return SearchScore(score: score, matchReasons: deduplicated(reasons))
    }

    private func fieldMatch(
        query: String,
        candidate: String?,
        exact: MatchReason = .appExact,
        prefix: MatchReason = .appPrefix,
        substring: MatchReason = .appSubstring
    ) -> SearchScore {
        guard query.isEmpty == false, let candidate else {
            return SearchScore(score: 0, matchReasons: [])
        }

        if candidate == query {
            return SearchScore(score: 60, matchReasons: [exact])
        }

        if candidate.hasPrefix(query) {
            return SearchScore(score: 32, matchReasons: [prefix])
        }

        if candidate.contains(query) {
            return SearchScore(score: 16, matchReasons: [substring])
        }

        return SearchScore(score: 0, matchReasons: [])
    }

    private func recentActivationBonus(for usage: WindowUsageRecord) -> Double {
        let age = currentDate().timeIntervalSince(usage.lastActivatedAt)
        let recencyWeight: Double

        switch age {
        case ..<3600:
            recencyWeight = 18
        case ..<86_400:
            recencyWeight = 12
        case ..<604_800:
            recencyWeight = 6
        default:
            recencyWeight = 2
        }

        return min(10, Double(usage.activationCount)) + recencyWeight
    }

    private func deduplicated(_ reasons: [MatchReason]) -> [MatchReason] {
        var seen = Set<MatchReason>()
        return reasons.filter { seen.insert($0).inserted }
    }

    static func normalize(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.isEmpty == false else {
            return nil
        }

        return trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).lowercased()
    }

    static func queryFingerprint(for query: WindowQuery) -> String {
        let segments = [
            query.command.rawValue,
            "app:\(normalize(query.appName) ?? "")",
            "title:\(normalize(query.title) ?? "")",
            "screen:\(normalize(query.screen) ?? "")",
            "terms:\(query.terms.compactMap(normalize).joined(separator: ","))"
        ]

        return segments.joined(separator: "|")
    }
}
