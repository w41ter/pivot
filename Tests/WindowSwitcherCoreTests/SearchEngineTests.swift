import CoreGraphics
import XCTest
@testable import WindowSwitcherCore

final class SearchEngineTests: XCTestCase {
    func testSearchFiltersByTitleAndApp() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "terminal-cloud", appName: "Terminal", title: "cloud-prod"),
            makeWindow(id: "terminal-local", appName: "Terminal", title: "local-dev"),
            makeWindow(id: "xcode-cloud", appName: "Xcode", title: "Cloud Sync")
        ]

        let query = QueryParser().parse("/win app:terminal title:cloud")
        let results = engine.evaluate(query: query, windows: windows, history: .empty)

        XCTAssertEqual(results.map(\.window.id.rawValue), ["terminal-cloud"])
    }

    func testSearchRanksPreferredAndRecentResultFirst() {
        let engine = SearchEngine(
            scorer: SearchScorer(
                currentDate: { Date(timeIntervalSince1970: 10_000) }
            )
        )
        let query = QueryParser().parse("/win repo")
        let fingerprint = SearchScorer.queryFingerprint(for: query)
        let windows = [
            makeWindow(id: "preferred", appName: "Terminal", title: "repo-alpha"),
            makeWindow(id: "other", appName: "Terminal", title: "repo-beta")
        ]
        let history = UsageHistory(
            windows: [
                "preferred": WindowUsageRecord(
                    windowID: "preferred",
                    activationCount: 3,
                    lastActivatedAt: Date(timeIntervalSince1970: 9_900)
                )
            ],
            queryPreferences: [
                fingerprint: "preferred"
            ]
        )

        let results = engine.evaluate(query: query, windows: windows, history: history)

        XCTAssertEqual(results.first?.window.id.rawValue, "preferred")
    }
}
