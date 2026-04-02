import XCTest
@testable import PivotCore

final class LauncherViewModelTests: XCTestCase {
    @MainActor
    func testUnauthorizedPresentShowsUnavailableState() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .denied,
            permissionStatusProvider: { .denied }
        )

        viewModel.present(windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")], apps: nil, inputText: "", permissionState: .denied)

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
    viewModel.onInputChanged("/win terminal")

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

        presentLauncher(viewModel, windows: windows, inputText: "/win ")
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
        XCTAssertEqual(viewModel.state.items.count, 4)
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
    func testTabCompletesAppCommand() {
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        presentLauncher(viewModel)
        viewModel.onInputChanged("/a")
        viewModel.handleTab()

        XCTAssertEqual(viewModel.state.inputText, "/app ")
        XCTAssertEqual(viewModel.state.mode, .appResults)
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
    func testTabCompletesRuntimeCommandWithoutExecutingIt() {
        var openRuntimeCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            runtimeOpener: { openRuntimeCount += 1 }
        )

        presentLauncher(viewModel)
        viewModel.onInputChanged("/r")
        viewModel.handleTab()

        XCTAssertEqual(openRuntimeCount, 0)
        XCTAssertEqual(viewModel.state.inputText, "/runtime")
        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.selectedIndex, 0)
    }

    @MainActor
    func testTabDoesNotMoveResultSelectionOutsideCommandSuggestionMode() {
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

        XCTAssertEqual(viewModel.state.selectedIndex, 0)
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
    func testConfirmSelectionOpensRuntimeForHighlightedCommand() async {
        var openRuntimeCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            runtimeOpener: { openRuntimeCount += 1 }
        )

        presentLauncher(viewModel)
        viewModel.onInputChanged("/runtime")

        guard case let .command(command) = viewModel.state.items[viewModel.state.selectedIndex ?? 0] else {
            return XCTFail("Expected command suggestion item")
        }

        XCTAssertEqual(command.command, "/runtime")

        await viewModel.confirmSelection()

        XCTAssertEqual(openRuntimeCount, 1)
        XCTAssertFalse(viewModel.isVisible)
        XCTAssertEqual(viewModel.state.inputText, "")
    }

    @MainActor
    func testAppSearchCanActivateChineseMatchedAppWithPinyinInput() async {
        let apps = [
            makeApp(appName: "飞书", bundleID: "com.feishu.app"),
            makeApp(appName: "Finder", bundleID: "com.apple.finder")
        ]
        var activatedAppIDs: [String] = []
        let viewModel = LauncherViewModel(
            apps: apps,
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            appActivator: { app in
                activatedAppIDs.append(app.id.rawValue)
            }
        )

        presentLauncher(viewModel, apps: apps)
        viewModel.onInputChanged("/app feishu")

        XCTAssertEqual(viewModel.state.mode, .appResults)
        XCTAssertEqual(viewModel.state.items.count, 1)

        await viewModel.confirmSelection()

        XCTAssertEqual(activatedAppIDs, ["com.feishu.app"])
        XCTAssertFalse(viewModel.isVisible)
    }

    @MainActor
    func testInvalidRuntimeCommandDoesNotRouteToRuntimeWindow() async {
        var openRuntimeCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            runtimeOpener: { openRuntimeCount += 1 }
        )

        presentLauncher(viewModel)
        viewModel.onInputChanged("/runtime extra")
        await viewModel.confirmSelection()

        XCTAssertEqual(openRuntimeCount, 0)
        XCTAssertEqual(viewModel.state.mode, .commandSuggestions)
        XCTAssertEqual(viewModel.state.message?.text, "No command suggestions match /runtime extra.")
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
    viewModel.onInputChanged("/win terminal")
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
        viewModel.onInputChanged("/win terminal")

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

        viewModel.present(windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")], apps: nil, inputText: "x", permissionState: .authorized)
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

        viewModel.onInputChanged("/win proj")

        XCTAssertTrue(viewModel.isVisible)
        XCTAssertEqual(viewModel.state.inputText, "/win proj")
    }

    @MainActor
    func testPlainTextInputRequiresExplicitWinCommand() {
        let viewModel = LauncherViewModel(
            windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")],
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized }
        )

        presentLauncher(viewModel, windows: [makeWindow(id: "1", appName: "Xcode", title: "Project")])
        viewModel.onInputChanged("xcode")

        XCTAssertEqual(viewModel.state.mode, .windowResults)
        XCTAssertTrue(viewModel.state.items.isEmpty)
        XCTAssertEqual(viewModel.state.message?.kind, .info)
        XCTAssertEqual(viewModel.state.message?.text, "Type /win to search windows or /app to search apps.")
    }

    @MainActor
    func testPresentWithoutWindowsDoesNotRequestLoadingUntilExplicitWinInput() {
        var refreshRequestCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            requestSearchRefresh: { _ in refreshRequestCount += 1 }
        )

        presentLauncher(viewModel, windows: nil)

        XCTAssertEqual(refreshRequestCount, 0)
        XCTAssertFalse(viewModel.state.isLoading)

        viewModel.onInputChanged("/")
        XCTAssertEqual(refreshRequestCount, 0)
        XCTAssertFalse(viewModel.state.isLoading)

        viewModel.onInputChanged("/win ")
        XCTAssertEqual(refreshRequestCount, 1)
        XCTAssertTrue(viewModel.state.isLoading)
        XCTAssertEqual(viewModel.state.message?.text, "Loading windows...")
    }

    @MainActor
    func testExplicitWinInputOnlyRequestsWindowsOncePerSession() {
        var refreshRequestCount = 0
        let viewModel = LauncherViewModel(
            initialPermissionState: .authorized,
            permissionStatusProvider: { .authorized },
            requestSearchRefresh: { _ in refreshRequestCount += 1 }
        )

        presentLauncher(viewModel, windows: nil)
        viewModel.onInputChanged("/win ")
        viewModel.onInputChanged("/win finder")

        XCTAssertEqual(refreshRequestCount, 1)

        viewModel.updateWindows([])
        viewModel.onInputChanged("/win terminal")

        XCTAssertEqual(refreshRequestCount, 1)
        XCTAssertFalse(viewModel.state.isLoading)
        XCTAssertEqual(viewModel.state.message?.text, "No switchable windows are available in the current snapshot.")
    }

    @MainActor
    private func presentLauncher(
        _ viewModel: LauncherViewModel,
        windows: [WindowRecord]? = nil,
        apps: [AppRecord]? = nil,
        inputText: String = ""
    ) {
        viewModel.present(windows: windows, apps: apps, inputText: inputText, permissionState: .authorized)
    }
}
