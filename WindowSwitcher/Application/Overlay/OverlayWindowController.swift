import AppKit
import SwiftUI

@MainActor
protocol OverlayPresenting: AnyObject {
    func bind(viewModel: LauncherViewModel)
    func show()
    func hide()
    func update(state: LauncherState)
}

@MainActor
final class OverlayWindowController: OverlayPresenting {
    private(set) var state: LauncherState = .hidden
    private weak var panel: OverlayPanel?
    private var hostingController: NSHostingController<CompactLauncherView>?
    private weak var boundViewModel: LauncherViewModel?

    func bind(viewModel: LauncherViewModel) {
        boundViewModel = viewModel
        let hostingController = NSHostingController(rootView: CompactLauncherView(viewModel: viewModel))
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        self.hostingController = hostingController

        let panel = self.panel ?? makePanel()
        panel.contentViewController = hostingController
        self.panel = panel
    }

    func show() {
        guard let panel else { return }
        position(panel)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        AppLogger.ui.info("Overlay presenter show requested")
    }

    func hide() {
        update(state: .hidden)
        AppLogger.ui.info("Overlay presenter hide requested")
    }

    func update(state: LauncherState) {
        self.state = state
        guard let panel else { return }

        if state.isVisible {
            show()
        } else {
            panel.orderOut(nil)
        }

        AppLogger.ui.debug(
            """
            Overlay state updated: visible=\(state.isVisible, privacy: .public), \
            mode=\(String(describing: state.mode), privacy: .public), \
            appStatus=\(state.appStatus.displayName, privacy: .public), \
            status=\(state.message?.text ?? "none", privacy: .public)
            """
        )
    }

    private func makePanel() -> OverlayPanel {
        let panel = OverlayPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 320),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.animationBehavior = .utilityWindow
        return panel
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        panel.contentViewController?.view.layoutSubtreeIfNeeded()
        let targetSize = panel.contentViewController?.view.fittingSize ?? panel.frame.size
        let visibleFrame = screen.visibleFrame
        let origin = CGPoint(
            x: visibleFrame.midX - (targetSize.width / 2),
            y: visibleFrame.maxY - targetSize.height - 120
        )

        panel.setFrame(NSRect(origin: origin, size: targetSize), display: false)
    }
}

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
