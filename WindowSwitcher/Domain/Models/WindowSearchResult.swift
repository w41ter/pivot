import Foundation

enum MatchReason: Hashable, Equatable {
    case appExact
    case appPrefix
    case appSubstring
    case titleExact
    case titlePrefix
    case titleSubstring
    case workingDirSubstring
    case screenExact
    case screenIndex
    case freeTextTerm(String)
    case recentlyActivated
    case preferredForQuery
    case minimizedPenalty
}

struct WindowSearchResult: Identifiable, Equatable, Hashable {
    let id: WindowID
    let window: WindowRecord
    let score: Double
    let matchReasons: [MatchReason]

    init(window: WindowRecord, score: Double, matchReasons: [MatchReason]) {
        self.id = window.id
        self.window = window
        self.score = score
        self.matchReasons = matchReasons
    }

    var matchExplanation: String {
        guard matchReasons.isEmpty == false else {
            return "No explicit match reasons"
        }

        return matchReasons.map(\.displayText).joined(separator: ", ")
    }
}

private extension MatchReason {
    var displayText: String {
        switch self {
        case .appExact:
            return "app exact"
        case .appPrefix:
            return "app prefix"
        case .appSubstring:
            return "app substring"
        case .titleExact:
            return "title exact"
        case .titlePrefix:
            return "title prefix"
        case .titleSubstring:
            return "title substring"
        case .workingDirSubstring:
            return "working directory"
        case .screenExact:
            return "screen exact"
        case .screenIndex:
            return "screen index"
        case let .freeTextTerm(term):
            return "term \(term)"
        case .recentlyActivated:
            return "recently activated"
        case .preferredForQuery:
            return "query preference"
        case .minimizedPenalty:
            return "minimized penalty"
        }
    }
}
