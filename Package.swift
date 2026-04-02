// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PivotCore",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "PivotCore",
            targets: ["PivotCore"]
        )
    ],
    targets: [
        .target(
            name: "PivotCore",
            path: ".",
            exclude: [
                "build",
                ".build"
            ],
            sources: [
                "Pivot/App/AppLaunchConfiguration.swift",
                "Pivot/Application/Coordination/RuntimeCoordinator.swift",
                "Pivot/Application/Coordination/SettingsCoordinator.swift",
                "Pivot/Application/Search/SearchUseCase.swift",
                "Pivot/Application/Coordination/StatusCoordinator.swift",
                "Pivot/Application/Overlay/OverlayViewState.swift",
                "Pivot/Application/Overlay/OverlayViewModel.swift",
                "Pivot/Domain/Models/AppRecord.swift",
                "Pivot/Domain/Models/AppSearchResult.swift",
                "Pivot/Domain/Models/AppStatus.swift",
                "Pivot/Domain/Models/GlobalHotkeyRegistrationStatus.swift",
                "Pivot/Domain/Models/DisplayDirection.swift",
                "Pivot/Domain/Models/RuntimeLoadError.swift",
                "Pivot/Domain/Models/RuntimeSettings.swift",
                "Pivot/Domain/Models/RuntimeStatus.swift",
                "Pivot/Domain/Models/ScriptHotkeyRegistration.swift",
                "Pivot/Domain/Models/SharedAppStatus.swift",
                "Pivot/Domain/Models/ScreenDescriptor.swift",
                "Pivot/Domain/Models/UserSettings.swift",
                "Pivot/Domain/Models/UsageHistory.swift",
                "Pivot/Domain/Models/WindowQuery.swift",
                "Pivot/Domain/Models/WindowRecord.swift",
                "Pivot/Domain/Models/WindowSearchResult.swift",
                "Pivot/Platform/Accessibility/AccessibilityStatus.swift",
                "Pivot/Platform/Accessibility/AppActivationService.swift",
                "Pivot/Platform/Accessibility/AppDiscoveryService.swift",
                "Pivot/Platform/Accessibility/AXWindowMutationService.swift",
                "Pivot/Platform/Accessibility/WindowLayoutStore.swift",
                "Pivot/Platform/Hotkey/GlobalHotkeyService.swift",
                "Pivot/Platform/Hotkey/HotkeyRegistry.swift",
                "Pivot/Platform/Logging/AppLogger.swift",
                "Pivot/Platform/Persistence/SettingsStore.swift",
                "Pivot/Platform/Runtime/JavaScriptRuntimeHost.swift",
                "Pivot/Platform/Screens/DisplayGraphResolver.swift",
                "Pivot/Platform/Screens/ScreenService.swift",
                "Pivot/Domain/Search/QueryParser.swift",
                "Pivot/Domain/Search/AppSearchEngine.swift",
                "Pivot/Domain/Search/AppSearchIndex.swift",
                "Pivot/Domain/Search/SearchEngine.swift",
                "Pivot/Domain/Search/SearchScorer.swift",
                "Pivot/Domain/Search/PhoneticEncoding.swift",
                "Pivot/Domain/Search/WindowSearchIndex.swift"
            ]
        ),
        .testTarget(
            name: "PivotCoreTests",
            dependencies: ["PivotCore"],
            path: "Tests/PivotCoreTests"
        )
    ]
)
