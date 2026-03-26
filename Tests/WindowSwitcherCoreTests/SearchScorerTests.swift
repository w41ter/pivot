import CoreGraphics
import XCTest
@testable import WindowSwitcherCore

final class SearchScorerTests: XCTestCase {
    func testRecentPreferredWindowGetsHigherScore() {
        let scorer = SearchScorer(
            currentDate: { Date(timeIntervalSince1970: 20_000) }
        )
        let query = QueryParser().parse("/win repo")
        let fingerprint = SearchScorer.queryFingerprint(for: query)
        let preferredWindow = makeWindow(id: "preferred", appName: "Terminal", title: "repo")
        let otherWindow = makeWindow(id: "other", appName: "Terminal", title: "repo")
        let history = UsageHistory(
            windows: [
                "preferred": WindowUsageRecord(
                    windowID: "preferred",
                    activationCount: 4,
                    lastActivatedAt: Date(timeIntervalSince1970: 19_700)
                )
            ],
            queryPreferences: [
                fingerprint: "preferred"
            ]
        )

        let preferredScore = scorer.score(window: preferredWindow, query: query, history: history)
        let otherScore = scorer.score(window: otherWindow, query: query, history: history)

        XCTAssertGreaterThan(preferredScore.score, otherScore.score)
        XCTAssertTrue(preferredScore.matchReasons.contains(.recentlyActivated))
        XCTAssertTrue(preferredScore.matchReasons.contains(.preferredForQuery))
    }

    func testMinimizedWindowGetsPenalty() {
        let scorer = SearchScorer()
        let query = QueryParser().parse("/win terminal")
        let activeWindow = makeWindow(id: "active", appName: "Terminal", title: "terminal", isMinimized: false)
        let minimizedWindow = makeWindow(id: "minimized", appName: "Terminal", title: "terminal", isMinimized: true)

        let activeScore = scorer.score(window: activeWindow, query: query, history: .empty)
        let minimizedScore = scorer.score(window: minimizedWindow, query: query, history: .empty)

        XCTAssertGreaterThan(activeScore.score, minimizedScore.score)
        XCTAssertTrue(minimizedScore.matchReasons.contains(.minimizedPenalty))
    }
}
