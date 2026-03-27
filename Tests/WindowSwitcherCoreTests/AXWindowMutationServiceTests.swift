import CoreGraphics
import XCTest
@testable import WindowSwitcherCore

final class AXWindowMutationServiceTests: XCTestCase {
    func testMoveFocusedWindowUsesDirectionalNeighborAndClampsToVisibleFrame() throws {
        let source = makeScreen(
            id: "source",
            index: 1,
            name: "Source",
            frame: CGRect(x: 0, y: 0, width: 1200, height: 900),
            visibleFrame: CGRect(x: 0, y: 0, width: 1200, height: 860)
        )
        let destination = makeScreen(
            id: "destination",
            index: 2,
            name: "Destination",
            frame: CGRect(x: 1200, y: 0, width: 800, height: 700),
            visibleFrame: CGRect(x: 1200, y: 0, width: 780, height: 660)
        )
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: WindowLayoutIdentity(pid: 42, axWindowID: "focused"),
                frame: CGRect(x: 700, y: 200, width: 900, height: 700)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [source, destination]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        try service.moveFocusedWindow(in: .right)

        XCTAssertEqual(backend.setFrames.last?.0, WindowLayoutIdentity(pid: 42, axWindowID: "focused"))
        XCTAssertEqual(backend.setFrames.last?.1, CGRect(x: 1200, y: 0, width: 780, height: 660))
    }

    func testToggleMaximizeStoresAndRestoresOriginalFrame() throws {
        let screen = makeScreen(
            id: "main",
            index: 1,
            name: "Main",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 38, width: 1440, height: 822)
        )
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: WindowLayoutIdentity(pid: 7, axWindowID: "focused"),
                frame: CGRect(x: 100, y: 120, width: 900, height: 700)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        try service.toggleMaximizeFocusedWindow()

        XCTAssertEqual(backend.setFrames.last?.1, screen.visibleFrame)

        backend.currentSnapshot = AXWindowMutationSnapshot(
            identity: WindowLayoutIdentity(pid: 7, axWindowID: "focused"),
            frame: screen.visibleFrame
        )

        try service.toggleMaximizeFocusedWindow()

        XCTAssertEqual(backend.setFrames.last?.1, CGRect(x: 100, y: 120, width: 900, height: 700))
    }

    func testRestoreFailsWhenNoSavedLayoutExists() {
        let screen = makeScreen(id: "main", index: 1, name: "Main", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: WindowLayoutIdentity(pid: 1, axWindowID: "focused"),
                frame: CGRect(x: 10, y: 10, width: 300, height: 200)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        XCTAssertThrowsError(try service.restoreFocusedWindow()) { error in
            XCTAssertEqual(error as? AXWindowMutationError, .noStoredRestoreFrame)
        }
    }

    func testMaximizeDoesNotOverwriteExistingRestoreFrame() throws {
        let screen = makeScreen(
            id: "main",
            index: 1,
            name: "Main",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 38, width: 1440, height: 822)
        )
        let layoutStore = WindowLayoutStore()
        let identity = WindowLayoutIdentity(pid: 7, axWindowID: "focused")
        layoutStore.recordRestoreFrame(CGRect(x: 40, y: 60, width: 800, height: 600), for: identity)
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: identity,
                frame: CGRect(x: 100, y: 120, width: 900, height: 700)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: layoutStore
        )

        try service.maximizeFocusedWindow()
        try service.restoreFocusedWindow()

        XCTAssertEqual(backend.setFrames.first?.1, screen.visibleFrame)
        XCTAssertEqual(backend.setFrames.last?.1, CGRect(x: 40, y: 60, width: 800, height: 600))
    }

    func testRestoreConsumesSavedFrameAfterSingleUse() throws {
        let screen = makeScreen(id: "main", index: 1, name: "Main", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: WindowLayoutIdentity(pid: 1, axWindowID: "focused"),
                frame: CGRect(x: 10, y: 10, width: 300, height: 200)
            )
        )
        let layoutStore = WindowLayoutStore()
        layoutStore.recordRestoreFrame(CGRect(x: 30, y: 40, width: 500, height: 400), for: backend.currentSnapshot.identity)
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: layoutStore
        )

        try service.restoreFocusedWindow()

        XCTAssertEqual(backend.setFrames.last?.1, CGRect(x: 30, y: 40, width: 500, height: 400))
        XCTAssertThrowsError(try service.restoreFocusedWindow()) { error in
            XCTAssertEqual(error as? AXWindowMutationError, .noStoredRestoreFrame)
        }
    }

    func testMoveFailsWithoutAccessibilityPermission() {
        let backend = TestAXWindowMutationBackend(focusedWindowError: .accessibilityPermissionDenied)
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: []),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        XCTAssertThrowsError(try service.moveFocusedWindow(in: .left)) { error in
            XCTAssertEqual(error as? AXWindowMutationError, .accessibilityPermissionDenied)
        }
    }

    func testToggleMaximizeFailsWithoutAccessibilityPermission() {
        let backend = TestAXWindowMutationBackend(focusedWindowError: .accessibilityPermissionDenied)
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: []),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        XCTAssertThrowsError(try service.toggleMaximizeFocusedWindow()) { error in
            XCTAssertEqual(error as? AXWindowMutationError, .accessibilityPermissionDenied)
        }
    }

    func testMaximizeDoesNotPersistRestoreFrameWhenResizeIsUnsupported() {
        let screen = makeScreen(
            id: "main",
            index: 1,
            name: "Main",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 38, width: 1440, height: 822)
        )
        let layoutStore = WindowLayoutStore()
        let identity = WindowLayoutIdentity(pid: 7, axWindowID: "focused")
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: identity,
                frame: CGRect(x: 100, y: 120, width: 900, height: 700)
            )
        )
        backend.setFrameError = .unsupportedOperation(reason: "Unsupported")
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: layoutStore
        )

        XCTAssertThrowsError(try service.maximizeFocusedWindow()) { error in
            XCTAssertEqual(error as? AXWindowMutationError, .unsupportedOperation(reason: "Unsupported"))
        }
        XCTAssertNil(layoutStore.restoreFrame(for: identity))
    }

    func testRestoreKeepsSavedFrameWhenResizeIsUnsupported() {
        let screen = makeScreen(id: "main", index: 1, name: "Main", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let identity = WindowLayoutIdentity(pid: 1, axWindowID: "focused")
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: identity,
                frame: CGRect(x: 10, y: 10, width: 300, height: 200)
            )
        )
        backend.setFrameError = .unsupportedOperation(reason: "Unsupported")
        let layoutStore = WindowLayoutStore()
        let restoreFrame = CGRect(x: 30, y: 40, width: 500, height: 400)
        layoutStore.recordRestoreFrame(restoreFrame, for: identity)
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: layoutStore
        )

        XCTAssertThrowsError(try service.restoreFocusedWindow()) { error in
            XCTAssertEqual(error as? AXWindowMutationError, .unsupportedOperation(reason: "Unsupported"))
        }
        XCTAssertEqual(layoutStore.restoreFrame(for: identity), restoreFrame)
    }
}

private final class TestScreenProvider: ScreenProviding {
    let screens: [ScreenDescriptor]

    init(screens: [ScreenDescriptor]) {
        self.screens = screens
    }

    func currentActiveScreen() -> ScreenDescriptor? {
        screens.first
    }

    func screen(for frame: CGRect?) -> ScreenDescriptor? {
        guard let frame else { return nil }
        return screens.max(by: { lhs, rhs in
            lhs.frame.intersection(frame).area < rhs.frame.intersection(frame).area
        })
    }

    func allScreens() -> [ScreenDescriptor] {
        screens
    }
}

private final class TestAXWindowMutationBackend: AXWindowMutationBackend {
    var currentSnapshot: AXWindowMutationSnapshot
    let focusedWindowError: AXWindowMutationError?
    var setFrameError: AXWindowMutationError?
    private(set) var setFrames: [(WindowLayoutIdentity, CGRect)] = []

    init(
        focusedWindow: AXWindowMutationSnapshot = AXWindowMutationSnapshot(
            identity: WindowLayoutIdentity(pid: 1, axWindowID: "window"),
            frame: CGRect(x: 0, y: 0, width: 300, height: 200)
        ),
        focusedWindowError: AXWindowMutationError? = nil
    ) {
        self.currentSnapshot = focusedWindow
        self.focusedWindowError = focusedWindowError
    }

    func focusedWindow() throws -> AXWindowMutationSnapshot {
        if let focusedWindowError {
            throw focusedWindowError
        }
        return currentSnapshot
    }

    func setFrame(_ frame: CGRect, for identity: WindowLayoutIdentity) throws {
        if let setFrameError {
            throw setFrameError
        }
        setFrames.append((identity, frame))
        currentSnapshot = AXWindowMutationSnapshot(identity: identity, frame: frame)
    }
}

private extension CGRect {
    var area: CGFloat {
        guard isNull == false, isEmpty == false else { return 0 }
        return width * height
    }
}
