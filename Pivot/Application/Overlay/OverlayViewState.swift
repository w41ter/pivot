import CoreGraphics
import Foundation

struct LauncherState: Equatable {
    let inputText: String
    let mode: LauncherMode
    let items: [LauncherListItem]
    let selectedIndex: Int?
    let appStatus: AppStatus
    let message: LauncherMessage?
    let isLoading: Bool

    var isAvailable: Bool {
        mode != .unavailable
    }

    var isDropdownVisible: Bool {
        items.isEmpty == false
    }

    var visibleRowCount: Int {
        min(items.count, 5)
    }

    var unavailableMessage: LauncherMessage? {
        guard mode == .unavailable else { return nil }
        return message
    }

    var inlineStatusMessage: LauncherMessage? {
        guard mode != .unavailable else { return nil }
        guard items.isEmpty else { return nil }
        return message
    }

    static func initial(appStatus: AppStatus = .accessibilityPermissionMissing) -> LauncherState {
        LauncherState(
            inputText: "",
            mode: .windowResults,
            items: [],
            selectedIndex: nil,
            appStatus: appStatus,
            message: nil,
            isLoading: false
        )
    }
}

enum LauncherMode: Equatable {
    case unavailable
    case commandSuggestions
    case windowResults
    case appResults
}

enum LauncherListItem: Equatable, Identifiable {
    case command(CommandSuggestion)
    case window(WindowSearchResult)
    case app(AppSearchResult)

    var id: String {
        switch self {
        case let .command(command):
            return "command:\(command.id)"
        case let .window(result):
            return "window:\(result.id.rawValue)"
        case let .app(result):
            return "app:\(result.id.rawValue)"
        }
    }
}

struct LauncherMessage: Equatable {
    enum Kind: Equatable {
        case info
        case emptyResults
        case unavailable
        case error
    }

    let kind: Kind
    let text: String
}

struct CommandSuggestion: Equatable, Identifiable {
    let id: String
    let command: String
    let summary: String
    let completion: String
    let action: LauncherCommandAction
}

enum LauncherCommandAction: Equatable {
    case completeInput(replacement: String)
    case openSettings
    case openRuntime
}

enum OverlayHostLayoutCommand: Equatable {
    case reposition(size: CGSize)
}

struct OverlayHostLayoutCoordinator {
    private var isVisible = false
    private var lastMeasuredSize: CGSize?
    private var lastAppliedSize: CGSize?

    mutating func stateDidChange() -> OverlayHostLayoutCommand? {
        nil
    }

    mutating func visibilityDidChange(isVisible: Bool) -> OverlayHostLayoutCommand? {
        self.isVisible = isVisible

        guard isVisible, let lastMeasuredSize else {
            if isVisible == false {
                lastAppliedSize = nil
            }
            return nil
        }

        guard lastAppliedSize != lastMeasuredSize else { return nil }
        lastAppliedSize = lastMeasuredSize
        return .reposition(size: lastMeasuredSize)
    }

    mutating func contentLayoutDidChange(measuredSize: CGSize) -> OverlayHostLayoutCommand? {
        guard measuredSize.width > 0, measuredSize.height > 0 else { return nil }

        lastMeasuredSize = measuredSize

        guard isVisible else { return nil }
        guard lastAppliedSize != measuredSize else { return nil }

        lastAppliedSize = measuredSize
        return .reposition(size: measuredSize)
    }
}
