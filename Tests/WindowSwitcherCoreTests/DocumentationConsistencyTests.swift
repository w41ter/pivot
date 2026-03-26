import Foundation
import XCTest

final class DocumentationConsistencyTests: XCTestCase {
    func testProductDocumentMentionsUnifiedSettingsEntryPointsAndKeyboardRules() throws {
        let productDocument = try loadDocument(at: "docs/product.md")

        XCTAssertTrue(productDocument.contains("- a Settings action in the menu bar item"))
        XCTAssertTrue(productDocument.contains("- `/settings` from the launcher"))
        XCTAssertTrue(productDocument.contains("- the standard macOS Settings scene for direct access"))
        XCTAssertTrue(productDocument.contains("- `Tab` otherwise moves selection forward through the result list by default"))
        XCTAssertTrue(productDocument.contains("- `Enter` confirms the currently highlighted result"))
        XCTAssertTrue(productDocument.contains("- `Esc` dismisses the launcher"))
    }

    func testTechnicalDesignMentionsSharedSettingsSurfaceAndFailureStates() throws {
        let technicalDesign = try loadDocument(at: "docs/technical-design.md")

        XCTAssertTrue(technicalDesign.contains("- open the same Settings scene whether invoked from menu bar, launcher command, or direct scene access"))
        XCTAssertTrue(technicalDesign.contains("- dedicated unavailable state when Accessibility permission is missing"))
        XCTAssertTrue(technicalDesign.contains("- no-result state distinct from unavailable state"))
        XCTAssertTrue(technicalDesign.contains("- expose failure in settings and menu bar"))
    }

    private func loadDocument(at relativePath: String) throws -> String {
        let testsDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let repositoryRoot = testsDirectory.deletingLastPathComponent().deletingLastPathComponent()
        let documentURL = repositoryRoot.appendingPathComponent(relativePath)
        return try String(contentsOf: documentURL, encoding: .utf8)
    }
}
