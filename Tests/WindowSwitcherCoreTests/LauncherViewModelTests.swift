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

        presentLauncher(viewModel, windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")])
        viewModel.onInputChanged("terminal")

        XCTAssertEqual(viewModel.state.mode, .windowResults)
        XCTAssertTrue(viewModel.state.items.isEmpty)
        XCTAssertFalse(viewModel.state.isDropdownVisible)
        XCTAssertEqual(viewModel.state.message?.kind, .emptyResults)
    }

    @MainActor
    func testMoveSelectionWrapsAcrossWindowResults() {
        let windows = [
            makeWindow(id: "1", appName: "Xcode", title: "Project Alpha"),
            makeWindow(id: "2", appName: "Terminal", title: "Project Beta")
        ]
        let viewModel = LauncherViewModel(
            windows: windows,
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        presentLauncher(viewModel, windows: windows)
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

        presentLauncher(viewModel)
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

        presentLauncher(viewModel)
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

        presentLauncher(viewModel)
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

        presentLauncher(viewModel)
        viewModel.onInputChanged("/s")
        viewModel.handleTab()

        XCTAssertEqual(openSettingsCount, 0)
        XCTAssertEqual(viewModel.state.inputText, "/settings")
        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.selectedIndex, 0)
    }

    @MainActor
    func testTabReturnsToResultNavigationAfterCommandCompletion() {
        let windows = [
            makeWindow(id: "1", appName: "Feishu", title: "Chat"),
            makeWindow(id: "2", appName: "Finder", title: "Documents")
        ]
        let viewModel = LauncherViewModel(
            windows: windows,
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        presentLauncher(viewModel, windows: windows)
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

        presentLauncher(viewModel)
        viewModel.onInputChanged("/")
        viewModel.moveSelectionDown()

        guard case let .command(command) = viewModel.state.items[viewModel.state.selectedIndex ?? 0] else {
            return XCTFail("Expected command suggestion item")
        }

        XCTAssertEqual(command.command, "/settings")

        await viewModel.confirmSelection()

        XCTAssertEqual(openSettingsCount, 1)
        XCTAssertFalse(viewModel.isVisible)
        XCTAssertEqual(viewModel.state.inputText, "")
    }

    @MainActor
    func testUnknownCommandDoesNotFallBackToWindowSearch() async {
        let windows = [makeWindow(id: "1", appName: "Xcode", title: "Workspace")]
        var activatedWindowIDs: [String] = []
        let viewModel = LauncherViewModel(
            windows: windows,
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            windowActivator: { window in
                activatedWindowIDs.append(window.id.rawValue)
            }
        )

        presentLauncher(viewModel, windows: windows)
        viewModel.onInputChanged("/xxx")

        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertTrue(viewModel.state.items.isEmpty)
        XCTAssertEqual(viewModel.state.message?.text, "No command suggestions match /xxx.")

        await viewModel.confirmSelection()

        XCTAssertTrue(activatedWindowIDs.isEmpty)
    }

    @MainActor
    func testEnterWithNoSelectionDoesNothingForEmptyResults() async {
        let windows = [makeWindow(id: "1", appName: "Xcode", title: "Workspace")]
        var activatedWindowIDs: [String] = []
        let viewModel = LauncherViewModel(
            windows: windows,
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            windowActivator: { window in
                activatedWindowIDs.append(window.id.rawValue)
            }
        )

        presentLauncher(viewModel, windows: windows)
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
        let windows = [makeWindow(id: "1", appName: "Xcode", title: "Workspace")]
        let viewModel = LauncherViewModel(
            windows: windows,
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
        presentLauncher(viewModel, windows: windows)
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

        viewModel.present(windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")], inputText: "x", permissionState: .authorized)
        viewModel.dismiss()

        XCTAssertFalse(viewModel.isVisible)
        XCTAssertEqual(viewModel.state.inputText, "")
        XCTAssertEqual(viewModel.state.mode, .windowResults)
    }

    @MainActor
    func testInputChangesDoNotToggleVisibility() {
        let viewModel = LauncherViewModel(
            windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        presentLauncher(viewModel, windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")])
        XCTAssertTrue(viewModel.isVisible)

        viewModel.onInputChanged("proj")

        XCTAssertTrue(viewModel.isVisible)
        XCTAssertEqual(viewModel.state.inputText, "proj")
    }

    @MainActor
    private func presentLauncher(
        _ viewModel: LauncherViewModel,
        windows: [WindowRecord] = [],
        inputText: String = ""
    ) {
        viewModel.present(windows: windows, inputText: inputText, permissionState: .authorized)
    }
}
