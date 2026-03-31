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

    func testRuntimeValidationNotesIncludeExampleScriptAndKnownLimitations() throws {
        let validationNotes = try loadDocument(at: "docs/runtime-validation.md")
        let exampleScript = try loadDocument(at: "examples/runtime-example.js")
        let apiDocument = try loadDocument(at: "docs/js-api.md")
        let exampleJSON = try loadDocument(at: "examples/runtime-move-window-hotkeys.json")

        XCTAssertTrue(validationNotes.contains("examples/runtime-example.js"))
        XCTAssertTrue(validationNotes.contains("Accessibility"))
        XCTAssertTrue(validationNotes.contains("部分应用"))
        XCTAssertTrue(exampleScript.contains("launcher.hotkey.register"))
        XCTAssertTrue(exampleScript.contains("focusedWindow()"))
        XCTAssertTrue(exampleScript.contains("moveOneScreenWest"))
        XCTAssertTrue(exampleScript.contains("toggleMaximize()"))
        XCTAssertTrue(exampleScript.contains("launcher.runtime.onError"))
        XCTAssertTrue(apiDocument.contains("launcher.runtime.onError"))
        XCTAssertTrue(apiDocument.contains("launcher.system.playAlertSound"))
        XCTAssertTrue(exampleJSON.contains("option+shift+up"))
        XCTAssertTrue(exampleJSON.contains("option+shift+down"))
        XCTAssertTrue(exampleJSON.contains("option+shift+left"))
        XCTAssertTrue(exampleJSON.contains("option+shift+right"))
    }

    private func loadDocument(at relativePath: String) throws -> String {
        let testsDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let repositoryRoot = testsDirectory.deletingLastPathComponent().deletingLastPathComponent()
        let documentURL = repositoryRoot.appendingPathComponent(relativePath)
        return try String(contentsOf: documentURL, encoding: .utf8)
    }
}
