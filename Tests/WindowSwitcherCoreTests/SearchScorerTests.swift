import CoreGraphics
import XCTest
@testable import WindowSwitcherCore

final class SearchScorerTests: XCTestCase {
    private let indexBuilder = WindowSearchIndexBuilder()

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

        let preferredScore = scorer.score(
            window: preferredWindow,
            index: indexBuilder.build(for: preferredWindow),
            query: query,
            history: history
        )
        let otherScore = scorer.score(
            window: otherWindow,
            index: indexBuilder.build(for: otherWindow),
            query: query,
            history: history
        )

        XCTAssertGreaterThan(preferredScore.score, otherScore.score)
        XCTAssertTrue(preferredScore.matchReasons.contains(.recentlyActivated))
        XCTAssertTrue(preferredScore.matchReasons.contains(.preferredForQuery))
    }

    func testMinimizedWindowGetsPenalty() {
        let scorer = SearchScorer()
        let query = QueryParser().parse("/win terminal")
        let activeWindow = makeWindow(id: "active", appName: "Terminal", title: "terminal", isMinimized: false)
        let minimizedWindow = makeWindow(id: "minimized", appName: "Terminal", title: "terminal", isMinimized: true)

        let activeScore = scorer.score(
            window: activeWindow,
            index: indexBuilder.build(for: activeWindow),
            query: query,
            history: .empty
        )
        let minimizedScore = scorer.score(
            window: minimizedWindow,
            index: indexBuilder.build(for: minimizedWindow),
            query: query,
            history: .empty
        )

        XCTAssertGreaterThan(activeScore.score, minimizedScore.score)
        XCTAssertTrue(minimizedScore.matchReasons.contains(.minimizedPenalty))
    }

    func testDirectChineseMatchScoresHigherThanFullPinyinAndInitials() {
        let scorer = SearchScorer()
        let window = makeWindow(id: "feishu", appName: "飞书", title: "工作台")

        let directScore = scorer.score(
            window: window,
            index: indexBuilder.build(for: window),
            query: QueryParser().parse("/win 飞书"),
            history: .empty
        )
        let fullPinyinScore = scorer.score(
            window: window,
            index: indexBuilder.build(for: window),
            query: QueryParser().parse("/win feishu"),
            history: .empty
        )
        let initialsScore = scorer.score(
            window: window,
            index: indexBuilder.build(for: window),
            query: QueryParser().parse("/win fs"),
            history: .empty
        )

        XCTAssertGreaterThan(directScore.score, fullPinyinScore.score)
        XCTAssertGreaterThan(fullPinyinScore.score, initialsScore.score)
        XCTAssertTrue(directScore.matchReasons.contains(.appExact))
        XCTAssertTrue(fullPinyinScore.matchReasons.contains(.appPhoneticFull))
        XCTAssertTrue(initialsScore.matchReasons.contains(.appPhoneticInitials))
    }
}
