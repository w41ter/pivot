import AppKit
import SwiftUI

@MainActor
protocol OverlayPresenting: AnyObject {
    func bind(viewModel: LauncherViewModel)
    func show()
    func hide()
}

@MainActor
final class OverlayWindowController: OverlayPresenting {
    private weak var panel: OverlayPanel?
    private var hostingController: NSHostingController<CompactLauncherView>?
    private weak var boundViewModel: LauncherViewModel?
    private var layoutCoordinator = OverlayHostLayoutCoordinator()

    func bind(viewModel: LauncherViewModel) {
        boundViewModel = viewModel
        let hostingController = NSHostingController(
            rootView: CompactLauncherView(
                viewModel: viewModel,
                onMeasuredSizeChange: { [weak self] measuredSize in
                    self?.contentLayoutDidChange(measuredSize: measuredSize)
                }
            )
        )
        hostingController.view.translatesAutoresizingMaskIntoConstraints = false
        self.hostingController = hostingController

        let panel = self.panel ?? makePanel()
        panel.onDismissRequested = { [weak self] in
            guard let self, self.boundViewModel?.isVisible == true else { return }
            self.boundViewModel?.dismiss()
        }
        panel.contentViewController = hostingController
        self.panel = panel
    }

    func show() {
        guard let panel else { return }
        let command = layoutCoordinator.visibilityDidChange(isVisible: true)
        apply(command, to: panel, fallbackToCurrentLayout: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        AppLogger.ui.info("Overlay presenter show requested")
    }

    func hide() {
        _ = layoutCoordinator.visibilityDidChange(isVisible: false)
        panel?.performProgrammaticHide()
        AppLogger.ui.info("Overlay presenter hide requested")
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

    private func contentLayoutDidChange(measuredSize: CGSize) {
        guard let panel else { return }

        let idealSize = idealContentSize(
            proposedWidth: measuredSize.width > 0 ? measuredSize.width : panel.frame.width
        )
        let command = layoutCoordinator.contentLayoutDidChange(measuredSize: idealSize)
        apply(command, to: panel, fallbackToCurrentLayout: false)
    }

    private func apply(
        _ command: OverlayHostLayoutCommand?,
        to panel: NSPanel,
        fallbackToCurrentLayout: Bool
    ) {
        switch command {
        case let .reposition(size):
            position(panel, size: size)
        case nil:
            guard fallbackToCurrentLayout else { return }
            position(panel, size: measuredSize(for: panel))
        }
    }

    private func measuredSize(for panel: NSPanel) -> CGSize {
        let proposedWidth = panel.frame.width > 0 ? panel.frame.width : 540
        return idealContentSize(proposedWidth: proposedWidth)
    }

    private func idealContentSize(proposedWidth: CGFloat) -> CGSize {
        guard let hostingController else { return .zero }

        let fitted = hostingController.sizeThatFits(
            in: CGSize(width: proposedWidth, height: .greatestFiniteMagnitude)
        )
        if fitted.width > 0, fitted.height > 0 {
            return fitted
        }

        hostingController.view.layoutSubtreeIfNeeded()
        return hostingController.view.fittingSize
    }

    private func position(_ panel: NSPanel, size: CGSize) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let contentNeedsDisplayBefore = panel.contentView?.needsDisplay ?? false
        let visibleFrame = screen.visibleFrame
        let origin = CGPoint(
            x: visibleFrame.midX - (size.width / 2),
            y: visibleFrame.maxY - size.height - 120
        )

        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        let contentNeedsDisplayAfter = panel.contentView?.needsDisplay ?? false
        AppLogger.ui.debug(
            """
            Overlay panel positioned with size \(Int(size.width), privacy: .public)x\(Int(size.height), privacy: .public) \
            at (\(Int(origin.x), privacy: .public), \(Int(origin.y), privacy: .public)); \
            contentNeedsDisplayBefore=\(contentNeedsDisplayBefore, privacy: .public), \
            contentNeedsDisplayAfter=\(contentNeedsDisplayAfter, privacy: .public)
            """
        )
    }
}

private final class OverlayPanel: NSPanel {
    var onDismissRequested: (() -> Void)?
    private var suppressDismissOnResign = false

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func resignKey() {
        super.resignKey()

        guard suppressDismissOnResign == false else { return }
        guard isVisible else { return }

        AppLogger.ui.debug("Overlay panel resigned key status; dismissing launcher")
        onDismissRequested?()
    }

    func performProgrammaticHide() {
        suppressDismissOnResign = true
        orderOut(nil)
        suppressDismissOnResign = false
    }
}
