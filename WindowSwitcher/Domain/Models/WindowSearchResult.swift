import Foundation

struct WindowSearchResult: Identifiable, Equatable {
    let id: UUID
    let window: WindowRecord
    let score: Double
    let matchExplanation: String

    init(id: UUID = UUID(), window: WindowRecord, score: Double, matchExplanation: String) {
        self.id = id
        self.window = window
        self.score = score
        self.matchExplanation = matchExplanation
    }
}
