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

    func testSearchMatchesDirectChineseQuery() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "feishu", appName: "飞书", title: "消息"),
            makeWindow(id: "finder", appName: "Finder", title: "Documents")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/win 飞书"), windows: windows, history: .empty)

        XCTAssertEqual(results.map(\.window.id.rawValue), ["feishu"])
    }

    func testSearchMatchesFullPinyinQuery() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "feishu", appName: "飞书", title: "消息"),
            makeWindow(id: "finder", appName: "Finder", title: "Documents")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/win feishu"), windows: windows, history: .empty)

        XCTAssertEqual(results.map(\.window.id.rawValue), ["feishu"])
    }

    func testSearchMatchesInitialsQuery() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "feishu", appName: "飞书", title: "消息"),
            makeWindow(id: "finder", appName: "Finder", title: "Documents")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/win fs"), windows: windows, history: .empty)

        XCTAssertEqual(results.map(\.window.id.rawValue), ["feishu"])
    }

    func testSearchReturnsChineseAndPinyinMatchesAcrossQueries() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "direct", appName: "飞书", title: "协作"),
            makeWindow(id: "full", appName: "飞行", title: "feishu project"),
            makeWindow(id: "initials", appName: "Foo Studio", title: "workspace")
        ]

        let chineseResults = engine.evaluate(query: QueryParser().parse("/win 飞书"), windows: windows, history: .empty)
        XCTAssertEqual(chineseResults.map(\.window.id.rawValue), ["direct"])

        let pinyinResults = engine.evaluate(query: QueryParser().parse("/win feishu"), windows: windows, history: .empty)
        XCTAssertTrue(pinyinResults.map(\.window.id.rawValue).contains("direct"))
        XCTAssertTrue(pinyinResults.map(\.window.id.rawValue).contains("full"))

        let initialsResults = engine.evaluate(query: QueryParser().parse("/win fs"), windows: windows, history: .empty)
        XCTAssertTrue(initialsResults.map(\.window.id.rawValue).contains("direct"))
        XCTAssertTrue(initialsResults.map(\.window.id.rawValue).contains("initials"))
    }

    func testEnglishSearchExperienceRemainsUnchanged() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "feishu-en", appName: "Feishu", title: "Docs"),
            makeWindow(id: "finder", appName: "Finder", title: "Documents"),
            makeWindow(id: "terminal", appName: "Terminal", title: "workspace")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/win find"), windows: windows, history: .empty)

        XCTAssertEqual(results.map(\.window.id.rawValue), ["finder"])
    }

    func testMixedFieldPinyinAndEnglishTermsCanMatchTogether() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "feishu-repo", appName: "飞书", title: "Repo Dashboard"),
            makeWindow(id: "feishu-docs", appName: "飞书", title: "Docs"),
            makeWindow(id: "repo-only", appName: "Terminal", title: "Repo Dashboard")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/win feishu repo"), windows: windows, history: .empty)

        XCTAssertEqual(results.map(\.window.id.rawValue), ["feishu-repo"])
    }
}
