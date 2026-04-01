import XCTest
@testable import PivotCore

final class AppSearchEngineTests: XCTestCase {
    func testAppSearchMatchesDirectChineseQuery() {
        let engine = AppSearchEngine()
        let apps = [
            makeApp(appName: "飞书", bundleID: "com.feishu.app"),
            makeApp(appName: "Finder", bundleID: "com.apple.finder")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/app 飞书"), apps: apps, history: .empty)

        XCTAssertEqual(results.map(\.app.appName), ["飞书"])
    }

    func testAppSearchMatchesFullPinyinQuery() {
        let engine = AppSearchEngine()
        let apps = [
            makeApp(appName: "飞书", bundleID: "com.feishu.app"),
            makeApp(appName: "Finder", bundleID: "com.apple.finder")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/app feishu"), apps: apps, history: .empty)

        XCTAssertEqual(results.map(\.app.appName), ["飞书"])
    }

    func testAppSearchMatchesBundleIdentifierTerm() {
        let engine = AppSearchEngine()
        let apps = [
            makeApp(appName: "飞书", bundleID: "com.feishu.app"),
            makeApp(appName: "Finder", bundleID: "com.apple.finder")
        ]

        let results = engine.evaluate(query: QueryParser().parse("/app com.feishu"), apps: apps, history: .empty)

        XCTAssertEqual(results.map(\.app.appName), ["飞书"])
    }
}