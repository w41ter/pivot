import Foundation

protocol WindowMetadataResolving: AnyObject {
    func resolve(_ windows: [DiscoveredWindow]) -> [WindowRecord]
}

final class WindowMetadataResolver: WindowMetadataResolving {
    private let screenService: ScreenProviding

    init(screenService: ScreenProviding) {
        self.screenService = screenService
    }

    func resolve(_ windows: [DiscoveredWindow]) -> [WindowRecord] {
        windows.map { window in
            let screenDescriptor = screenService.screen(for: window.frame)
            let screenName = screenDescriptor.map { "\($0.name) (Display \($0.index))" } ?? "Unknown Display"

            return WindowRecord(
                pid: window.pid,
                windowIndex: window.windowIndex,
                bundleID: window.bundleID,
                appName: normalizedAppName(window.appName),
                title: normalizedTitle(window.title),
                frame: window.frame,
                screenName: screenName,
                isMinimized: window.isMinimized
            )
        }
    }

    private func normalizedAppName(_ appName: String) -> String {
        let trimmed = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown App" : trimmed
    }

    private func normalizedTitle(_ title: String?) -> String {
        guard let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.isEmpty == false else {
            return "(Untitled Window)"
        }

        return trimmed
    }
}
