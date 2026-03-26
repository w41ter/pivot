import XCTest
@testable import WindowSwitcherCore

final class LauncherViewModelTests: XCTestCase {
    @MainActor
    func testUnauthorizedPresentShowsUnavailableState() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .denied,
            permissionStatusProvider: { .denied }
        )

        viewModel.present(windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")], inputText: "", permissionState: .denied)

        XCTAssertEqual(viewModel.state.mode, .unavailable)
        XCTAssertTrue(viewModel.state.items.isEmpty)
        XCTAssertEqual(viewModel.state.message?.kind, .unavailable)
        XCTAssertEqual(viewModel.state.appStatus, .accessibilityPermissionMissing)
    }

    @MainActor
    func testAuthorizedSearchWithNoResultsShowsEmptyResultsMessageWithoutDropdown() {
        let viewModel = LauncherViewModel(
            windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.onInputChanged("terminal")

        XCTAssertEqual(viewModel.state.mode, .windowResults)
        XCTAssertTrue(viewModel.state.items.isEmpty)
        XCTAssertFalse(viewModel.state.isDropdownVisible)
        XCTAssertEqual(viewModel.state.message?.kind, .emptyResults)
    }

    @MainActor
    func testMoveSelectionWrapsAcrossWindowResults() {
        let viewModel = LauncherViewModel(
            windows: [
                makeWindow(id: "1", appName: "Xcode", title: "Project Alpha"),
                makeWindow(id: "2", appName: "Terminal", title: "Project Beta")
            ],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        XCTAssertEqual(viewModel.state.selectedIndex, 0)

        viewModel.moveSelectionUp()
        XCTAssertEqual(viewModel.state.selectedIndex, 1)

        viewModel.moveSelectionDown()
        XCTAssertEqual(viewModel.state.selectedIndex, 0)
    }

    @MainActor
    func testSlashInputShowsCommandSuggestions() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.onInputChanged("/")

        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.items.count, 2)
        XCTAssertEqual(viewModel.state.selectedIndex, 0)

        guard case let .command(command) = viewModel.state.items[0] else {
            return XCTFail("Expected command suggestion item")
        }

        XCTAssertEqual(command.command, "/win")
        XCTAssertFalse(command.summary.isEmpty)
    }

    @MainActor
    func testPartialCommandFiltersSuggestions() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.onInputChanged("/w")

        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.items.count, 1)

        guard case let .command(command) = viewModel.state.items[0] else {
            return XCTFail("Expected command suggestion item")
        }

        XCTAssertEqual(command.command, "/win")
    }

    @MainActor
    func testTabCompletesHighlightedCommand() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.onInputChanged("/w")
        viewModel.handleTab()

        XCTAssertEqual(viewModel.state.inputText, "/win ")
        XCTAssertEqual(viewModel.state.mode, .windowResults)
    }

    @MainActor
    func testTabCompletesSettingsCommandWithoutExecutingIt() {
        var openSettingsCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            settingsOpener: { openSettingsCount += 1 }
        )

        viewModel.onInputChanged("/s")
        viewModel.handleTab()

        XCTAssertEqual(openSettingsCount, 0)
        XCTAssertEqual(viewModel.state.inputText, "/settings")
        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.selectedIndex, 0)
    }

    @MainActor
    func testTabReturnsToResultNavigationAfterCommandCompletion() {
        let viewModel = LauncherViewModel(
            windows: [
                makeWindow(id: "1", appName: "Feishu", title: "Chat"),
                makeWindow(id: "2", appName: "Finder", title: "Documents")
            ],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.onInputChanged("/win f")
        XCTAssertEqual(viewModel.state.mode, .windowResults)
        XCTAssertEqual(viewModel.state.selectedIndex, 0)

        viewModel.handleTab()

        XCTAssertEqual(viewModel.state.selectedIndex, 1)
    }

    @MainActor
    func testConfirmSelectionOpensSettingsForHighlightedCommand() async {
        var openSettingsCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            settingsOpener: { openSettingsCount += 1 }
        )

        viewModel.onInputChanged("/")
        viewModel.moveSelectionDown()

        guard case let .command(command) = viewModel.state.items[viewModel.state.selectedIndex ?? 0] else {
            return XCTFail("Expected command suggestion item")
        }

        XCTAssertEqual(command.command, "/settings")

        await viewModel.confirmSelection()

        XCTAssertEqual(openSettingsCount, 1)
        XCTAssertEqual(viewModel.state, .hidden)
    }

    @MainActor
    func testUnknownCommandDoesNotFallBackToWindowSearch() async {
        var activatedWindowIDs: [String] = []
        let viewModel = LauncherViewModel(
            windows: [makeWindow(id: "1", appName: "Xcode", title: "Workspace")],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            windowActivator: { window in
                activatedWindowIDs.append(window.id.rawValue)
            }
        )

        viewModel.onInputChanged("/xxx")

        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertTrue(viewModel.state.items.isEmpty)
        XCTAssertEqual(viewModel.state.message?.text, "No command suggestions match /xxx.")

        await viewModel.confirmSelection()

        XCTAssertTrue(activatedWindowIDs.isEmpty)
    }

    @MainActor
    func testEnterWithNoSelectionDoesNothingForEmptyResults() async {
        var activatedWindowIDs: [String] = []
        let viewModel = LauncherViewModel(
            windows: [makeWindow(id: "1", appName: "Xcode", title: "Workspace")],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            windowActivator: { window in
                activatedWindowIDs.append(window.id.rawValue)
            }
        )

        viewModel.onInputChanged("terminal")
        await viewModel.confirmSelection()

        XCTAssertTrue(activatedWindowIDs.isEmpty)
        XCTAssertEqual(viewModel.state.message?.kind, .emptyResults)
        XCTAssertEqual(viewModel.state.message?.text, "No switchable windows match the current input.")
    }

    @MainActor
    func testSharedAppStatusUpdatePropagatesHotkeyFailureIntoLauncherState() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.updateSharedAppStatus(
            SharedAppStatus(
                accessibilityStatus: .authorized,
                hotkeyRegistrationStatus: .unavailable(
                    hotkey: .overlayToggle,
                    reason: "Shortcut is already in use."
                )
            )
        )

        XCTAssertEqual(
            viewModel.state.appStatus,
            .hotkeyUnavailable(reason: "Shortcut is already in use.")
        )
    }

    @MainActor
    func testHotkeyUnavailableStateDoesNotReplaceNoResultsMessage() {
        let viewModel = LauncherViewModel(
            windows: [makeWindow(id: "1", appName: "Xcode", title: "Workspace")],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.updateSharedAppStatus(
            SharedAppStatus(
                accessibilityStatus: .authorized,
                hotkeyRegistrationStatus: .unavailable(
                    hotkey: .overlayToggle,
                    reason: "Shortcut is already in use."
                )
            )
        )
        viewModel.onInputChanged("terminal")

        XCTAssertEqual(
            viewModel.state.appStatus,
            .hotkeyUnavailable(reason: "Shortcut is already in use.")
        )
        XCTAssertEqual(viewModel.state.message?.kind, .emptyResults)
        XCTAssertEqual(viewModel.state.message?.text, "No switchable windows match the current input.")
    }

    @MainActor
    func testDismissTransitionsToHiddenState() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.dismiss()

        XCTAssertEqual(viewModel.state, .hidden)
    }
}
