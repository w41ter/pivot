import CoreGraphics
import Foundation

@main
struct WindowSwitcherCoreTestRunner {
    static func main() {
        testBareInputDefaultsToWinQuery()
        testStructuredFiltersAreExtracted()
        testUnsupportedCommandIsInvalid()
        testSearchFiltersByTitleAndApp()
        testSearchRanksPreferredAndRecentResultFirst()
        testRecentPreferredWindowGetsHigherScore()
        testMinimizedWindowGetsPenalty()
        print("WindowSwitcherCoreTestRunner: all tests passed")
    }

    private static func testBareInputDefaultsToWinQuery() {
        let query = QueryParser().parse("vscode cloud")
        expect(query.command == .win, "Expected bare input to default to /win")
        expect(query.terms == ["vscode", "cloud"], "Expected bare terms to be preserved")
        expect(query.isValid, "Expected bare input to be valid")
    }

    private static func testStructuredFiltersAreExtracted() {
        let query = QueryParser().parse("/win app:Xcode title:WindowSwitcher screen:2")
        expect(query.appName == "Xcode", "Expected app filter to parse")
        expect(query.title == "WindowSwitcher", "Expected title filter to parse")
        expect(query.screen == "2", "Expected screen filter to parse")
        expect(query.isValid, "Expected /win query to be valid")
    }

    private static func testUnsupportedCommandIsInvalid() {
        let query = QueryParser().parse("/tab safari")
        expect(query.isValid == false, "Expected unsupported command to be invalid")
        expect(query.terms.isEmpty, "Expected unsupported command to drop terms")
    }

    private static func testSearchFiltersByTitleAndApp() {
        let engine = SearchEngine()
        let windows = [
            makeWindow(id: "terminal-cloud", appName: "Terminal", title: "cloud-prod"),
            makeWindow(id: "terminal-local", appName: "Terminal", title: "local-dev"),
            makeWindow(id: "xcode-cloud", appName: "Xcode", title: "Cloud Sync")
        ]
        let query = QueryParser().parse("/win app:terminal title:cloud")
        let results = engine.evaluate(query: query, windows: windows, history: .empty)
        expect(results.map(\.window.id.rawValue) == ["terminal-cloud"], "Expected app/title filters to AND together")
    }

    private static func testSearchRanksPreferredAndRecentResultFirst() {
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
        expect(results.first?.window.id.rawValue == "preferred", "Expected preferred recent result to rank first")
    }

    private static func testRecentPreferredWindowGetsHigherScore() {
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
        expect(preferredScore.score > otherScore.score, "Expected preferred recent window to score higher")
        expect(preferredScore.matchReasons.contains(.recentlyActivated), "Expected recent usage reason")
        expect(preferredScore.matchReasons.contains(.preferredForQuery), "Expected preferred query reason")
    }

    private static func testMinimizedWindowGetsPenalty() {
        let scorer = SearchScorer()
        let query = QueryParser().parse("/win terminal")
        let activeWindow = makeWindow(id: "active", appName: "Terminal", title: "terminal", isMinimized: false)
        let minimizedWindow = makeWindow(id: "minimized", appName: "Terminal", title: "terminal", isMinimized: true)
        let activeScore = scorer.score(window: activeWindow, query: query, history: .empty)
        let minimizedScore = scorer.score(window: minimizedWindow, query: query, history: .empty)
        expect(activeScore.score > minimizedScore.score, "Expected minimized window penalty")
        expect(minimizedScore.matchReasons.contains(.minimizedPenalty), "Expected minimized penalty reason")
    }

    private static func makeWindow(
        id: String,
        appName: String,
        title: String,
        isMinimized: Bool = false,
        screenName: String = "Built-in",
        screenIndex: Int = 1,
        workingDirectory: String? = nil
    ) -> WindowRecord {
        WindowRecord(
            id: WindowID(rawValue: id),
            platformRef: WindowPlatformReference(axWindowID: id, pid: 42, windowIndex: 0),
            pid: 42,
            appName: appName,
            bundleID: nil,
            title: title,
            isMinimized: isMinimized,
            frame: CGRect(x: 40, y: 40, width: 800, height: 600),
            screen: ScreenDescriptor(
                id: "screen-\(screenIndex)",
                index: screenIndex,
                name: screenName,
                frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
            ),
            workingDir: workingDirectory
        )
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else {
            fputs("Test failure: \(message)\n", stderr)
            exit(1)
        }
    }
}
