import XCTest
@testable import WindowSwitcherCore

final class QueryParserTests: XCTestCase {
    func testBareInputDefaultsToWinQuery() {
        let query = QueryParser().parse("vscode cloud")

        XCTAssertEqual(query.command, .win)
        XCTAssertEqual(query.terms, ["vscode", "cloud"])
        XCTAssertTrue(query.isValid)
    }

    func testStructuredFiltersAreExtracted() {
        let query = QueryParser().parse("/win app:Xcode title:WindowSwitcher screen:2")

        XCTAssertEqual(query.appName, "Xcode")
        XCTAssertEqual(query.title, "WindowSwitcher")
        XCTAssertEqual(query.screen, "2")
        XCTAssertTrue(query.isValid)
    }

    func testUnsupportedCommandIsInvalid() {
        let query = QueryParser().parse("/tab safari")

        XCTAssertFalse(query.isValid)
        XCTAssertEqual(query.terms, [])
        XCTAssertEqual(query.command, .unknown("/tab"))
    }

    func testSettingsCommandParsesAsActionCommand() {
        let query = QueryParser().parse("/settings")

        XCTAssertEqual(query.command, .settings)
        XCTAssertTrue(query.isValid)
        XCTAssertTrue(query.opensSettings)
    }

    func testSettingsCommandRejectsUnexpectedArguments() {
        let query = QueryParser().parse("/settings extra")

        XCTAssertEqual(query.command, .settings)
        XCTAssertFalse(query.isValid)
    }

    func testRuntimeCommandParsesAsActionCommand() {
        let query = QueryParser().parse("/runtime")

        XCTAssertEqual(query.command, .runtime)
        XCTAssertTrue(query.isValid)
        XCTAssertTrue(query.opensRuntime)
    }

    func testRuntimeCommandRejectsUnexpectedArguments() {
        let query = QueryParser().parse("/runtime extra")

        XCTAssertEqual(query.command, .runtime)
        XCTAssertFalse(query.isValid)
    }
}
