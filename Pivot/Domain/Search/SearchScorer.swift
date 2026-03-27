import Foundation

struct SearchScore: Equatable {
    let score: Double
    let matchReasons: [MatchReason]
}

protocol SearchScoring {
    func score(window: WindowRecord, index: WindowSearchIndex, query: WindowQuery, history: UsageHistory) -> SearchScore
}

struct SearchScorer: SearchScoring {
    private let currentDate: () -> Date

    init(currentDate: @escaping () -> Date = Date.init) {
        self.currentDate = currentDate
    }

    func score(window: WindowRecord, index: WindowSearchIndex, query: WindowQuery, history: UsageHistory) -> SearchScore {
        let normalizedQueryTerms = query.terms.compactMap(Self.normalize)
        let normalizedAppFilter = Self.normalize(query.appName)
        let normalizedTitleFilter = Self.normalize(query.title)
        let normalizedScreenFilter = Self.normalize(query.screen)

        var score = 0.0
        var reasons: [MatchReason] = []

        if let appFilter = normalizedAppFilter {
            let appMatch = fieldMatch(
                query: appFilter,
                candidate: index.appName,
                phoneticFull: .appPhoneticFull,
                phoneticInitials: .appPhoneticInitials
            )
            score += appMatch.score
            reasons.append(contentsOf: appMatch.matchReasons)
        }

        if let titleFilter = normalizedTitleFilter {
            let titleMatch = fieldMatch(
                query: titleFilter,
                candidate: index.title,
                exact: .titleExact,
                prefix: .titlePrefix,
                substring: .titleSubstring,
                phoneticFull: .titlePhoneticFull,
                phoneticInitials: .titlePhoneticInitials
            )
            score += titleMatch.score
            reasons.append(contentsOf: titleMatch.matchReasons)
        }

        for term in normalizedQueryTerms where term.isEmpty == false {
            let termScore = scoreForFreeTextTerm(term, index: index)
            score += termScore.score
            reasons.append(contentsOf: termScore.matchReasons)
        }

        if let screenFilter = normalizedScreenFilter {
            let screenMatch = scoreForScreenFilter(screenFilter, index: index)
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

    private func scoreForScreenFilter(_ filter: String, index: WindowSearchIndex) -> SearchScore {
        if index.screenIndex == filter {
            return SearchScore(score: 14, matchReasons: [.screenIndex])
        }

        guard let screenName = index.screenName else {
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

    private func scoreForFreeTextTerm(_ term: String, index: WindowSearchIndex) -> SearchScore {
        var score = 0.0
        var reasons: [MatchReason] = []

        let appMatch = fieldMatch(
            query: term,
            candidate: index.appName,
            phoneticFull: .appPhoneticFull,
            phoneticInitials: .appPhoneticInitials
        )
        if appMatch.score > 0 {
            score += appMatch.score
            reasons.append(contentsOf: appMatch.matchReasons)
            reasons.append(.freeTextTerm(term))
        }

        let titleMatch = fieldMatch(
            query: term,
            candidate: index.title,
            exact: .titleExact,
            prefix: .titlePrefix,
            substring: .titleSubstring,
            phoneticFull: .titlePhoneticFull,
            phoneticInitials: .titlePhoneticInitials
        )
        if titleMatch.score > 0 {
            score += titleMatch.score
            reasons.append(contentsOf: titleMatch.matchReasons)
            reasons.append(.freeTextTerm(term))
        }

        if let workingDir = index.workingDirectory, workingDir.contains(term) {
            score += 6
            reasons.append(.workingDirSubstring)
            reasons.append(.freeTextTerm(term))
        }

        return SearchScore(score: score, matchReasons: deduplicated(reasons))
    }

    private func fieldMatch(
        query: String,
        candidate: SearchableTextIndex,
        exact: MatchReason = .appExact,
        prefix: MatchReason = .appPrefix,
        substring: MatchReason = .appSubstring,
        phoneticFull: MatchReason,
        phoneticInitials: MatchReason
    ) -> SearchScore {
        guard query.isEmpty == false, candidate.normalized.isEmpty == false else {
            return SearchScore(score: 0, matchReasons: [])
        }

        if candidate.normalized == query {
            return SearchScore(score: 60, matchReasons: [exact])
        }

        if candidate.normalized.hasPrefix(query) {
            return SearchScore(score: 32, matchReasons: [prefix])
        }

        if candidate.normalized.contains(query) {
            return SearchScore(score: 16, matchReasons: [substring])
        }

        if let full = candidate.phonetic?.full {
            if full == query {
                return SearchScore(score: 28, matchReasons: [phoneticFull])
            }

            if full.hasPrefix(query) {
                return SearchScore(score: 20, matchReasons: [phoneticFull])
            }

            if full.contains(query) {
                return SearchScore(score: 12, matchReasons: [phoneticFull])
            }
        }

        if let initials = candidate.phonetic?.initials {
            if initials == query {
                return SearchScore(score: 10, matchReasons: [phoneticInitials])
            }

            if initials.hasPrefix(query) {
                return SearchScore(score: 8, matchReasons: [phoneticInitials])
            }

            if initials.contains(query) {
                return SearchScore(score: 6, matchReasons: [phoneticInitials])
            }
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
