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
    func testSlashInputCanEnterCommandSuggestionsMode() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.onInputChanged("/set")

        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.items.count, 1)

        guard case let .command(command) = viewModel.state.items[0] else {
            return XCTFail("Expected command suggestion item")
        }

        XCTAssertEqual(command.command, "/settings")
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
    func testDismissTransitionsToHiddenState() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        viewModel.dismiss()

        XCTAssertEqual(viewModel.state, .hidden)
    }
}
