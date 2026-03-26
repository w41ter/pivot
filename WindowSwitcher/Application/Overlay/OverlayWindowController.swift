import Foundation

@MainActor
protocol OverlayPresenting: AnyObject {
    func show()
    func hide()
    func update(state: OverlayViewState)
}

@MainActor
final class OverlayWindowController: OverlayPresenting {
    private(set) var state: OverlayViewState = .hidden

    func show() {
        update(state: .placeholderVisible)
        AppLogger.ui.info("Overlay presenter show requested")
    }

    func hide() {
        update(state: .hidden)
        AppLogger.ui.info("Overlay presenter hide requested")
    }

    func update(state: OverlayViewState) {
        self.state = state
        AppLogger.ui.debug(
            """
            Overlay state updated: visible=\(state.isVisible, privacy: .public), \
            content=\(String(describing: state.content), privacy: .public), \
            accessibility=\(state.accessibilityStatus.displayName, privacy: .public), \
            status=\(state.statusMessage, privacy: .public)
            """
        )
    }
}
