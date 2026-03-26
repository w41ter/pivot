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
            sources: [
                "WindowSwitcher/Application/Search/SearchUseCase.swift",
                "WindowSwitcher/Domain/Models/ScreenDescriptor.swift",
                "WindowSwitcher/Domain/Models/UsageHistory.swift",
                "WindowSwitcher/Domain/Models/WindowQuery.swift",
                "WindowSwitcher/Domain/Models/WindowRecord.swift",
                "WindowSwitcher/Domain/Models/WindowSearchResult.swift",
                "WindowSwitcher/Domain/Search/QueryParser.swift",
                "WindowSwitcher/Domain/Search/SearchEngine.swift",
                "WindowSwitcher/Domain/Search/SearchScorer.swift"
            ]
        ),
        .testTarget(
            name: "WindowSwitcherCoreTests",
            dependencies: ["WindowSwitcherCore"],
            path: "Tests/WindowSwitcherCoreTests"
        )
    ]
)
