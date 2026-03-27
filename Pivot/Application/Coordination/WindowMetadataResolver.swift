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

            return WindowRecord(
                platformRef: WindowPlatformReference(
                    axWindowID: window.axWindowID,
                    pid: window.pid,
                    windowIndex: window.windowIndex
                ),
                pid: window.pid,
                appName: normalizedAppName(window.appName),
                bundleID: window.bundleID,
                title: normalizedTitle(window.title),
                isMinimized: window.isMinimized,
                frame: window.frame,
                screen: screenDescriptor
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
