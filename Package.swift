// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WindowSwitcherCore",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "WindowSwitcherCore",
            targets: ["WindowSwitcherCore"]
        )
    ],
    targets: [
        .target(
            name: "WindowSwitcherCore",
            path: ".",
            exclude: [
                "build",
                ".build"
            ],
            sources: [
                "WindowSwitcher/App/AppLaunchConfiguration.swift",
                "WindowSwitcher/Application/Coordination/RuntimeCoordinator.swift",
                "WindowSwitcher/Application/Coordination/SettingsCoordinator.swift",
                "WindowSwitcher/Application/Search/SearchUseCase.swift",
                "WindowSwitcher/Application/Coordination/StatusCoordinator.swift",
                "WindowSwitcher/Application/Overlay/OverlayViewState.swift",
                "WindowSwitcher/Application/Overlay/OverlayViewModel.swift",
                "WindowSwitcher/Domain/Models/AppStatus.swift",
                "WindowSwitcher/Domain/Models/GlobalHotkeyRegistrationStatus.swift",
                "WindowSwitcher/Domain/Models/DisplayDirection.swift",
                "WindowSwitcher/Domain/Models/RuntimeLoadError.swift",
                "WindowSwitcher/Domain/Models/RuntimeSettings.swift",
                "WindowSwitcher/Domain/Models/RuntimeStatus.swift",
                "WindowSwitcher/Domain/Models/ScriptHotkeyRegistration.swift",
                "WindowSwitcher/Domain/Models/SharedAppStatus.swift",
                "WindowSwitcher/Domain/Models/ScreenDescriptor.swift",
                "WindowSwitcher/Domain/Models/UserSettings.swift",
                "WindowSwitcher/Domain/Models/UsageHistory.swift",
                "WindowSwitcher/Domain/Models/WindowQuery.swift",
                "WindowSwitcher/Domain/Models/WindowRecord.swift",
                "WindowSwitcher/Domain/Models/WindowSearchResult.swift",
                "WindowSwitcher/Platform/Accessibility/AccessibilityStatus.swift",
                "WindowSwitcher/Platform/Accessibility/AXWindowMutationService.swift",
                "WindowSwitcher/Platform/Accessibility/WindowLayoutStore.swift",
                "WindowSwitcher/Platform/Hotkey/GlobalHotkeyService.swift",
                "WindowSwitcher/Platform/Hotkey/HotkeyRegistry.swift",
                "WindowSwitcher/Platform/Logging/AppLogger.swift",
                "WindowSwitcher/Platform/Persistence/SettingsStore.swift",
                "WindowSwitcher/Platform/Runtime/JavaScriptRuntimeHost.swift",
                "WindowSwitcher/Platform/Screens/DisplayGraphResolver.swift",
                "WindowSwitcher/Platform/Screens/ScreenService.swift",
                "WindowSwitcher/Domain/Search/QueryParser.swift",
                "WindowSwitcher/Domain/Search/SearchEngine.swift",
                "WindowSwitcher/Domain/Search/SearchScorer.swift",
                "WindowSwitcher/Domain/Search/PhoneticEncoding.swift",
                "WindowSwitcher/Domain/Search/WindowSearchIndex.swift"
            ]
        ),
        .testTarget(
            name: "WindowSwitcherCoreTests",
            dependencies: ["WindowSwitcherCore"],
            path: "Tests/WindowSwitcherCoreTests"
        )
    ]
)
