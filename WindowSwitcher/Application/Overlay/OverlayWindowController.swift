import Foundation

@MainActor
protocol OverlayPresenting: AnyObject {
    func show()
    func hide()
    func update(state: LauncherState)
}

@MainActor
final class OverlayWindowController: OverlayPresenting {
    private(set) var state: LauncherState = .hidden

    func show() {
        AppLogger.ui.info("Overlay presenter show requested")
    }

    func hide() {
        update(state: .hidden)
        AppLogger.ui.info("Overlay presenter hide requested")
    }

    func update(state: LauncherState) {
        self.state = state
        AppLogger.ui.debug(
            """
            Overlay state updated: visible=\(state.isVisible, privacy: .public), \
            mode=\(String(describing: state.mode), privacy: .public), \
            appStatus=\(state.appStatus.displayName, privacy: .public), \
            status=\(state.message?.text ?? "none", privacy: .public)
            """
        )
    }
}
