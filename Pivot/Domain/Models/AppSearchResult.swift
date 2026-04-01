import Foundation

struct AppSearchResult: Identifiable, Equatable, Hashable {
    let id: AppID
    let app: AppRecord
    let score: Double
    let matchReasons: [MatchReason]

    init(app: AppRecord, score: Double, matchReasons: [MatchReason]) {
        self.id = app.id
        self.app = app
        self.score = score
        self.matchReasons = matchReasons
    }
}