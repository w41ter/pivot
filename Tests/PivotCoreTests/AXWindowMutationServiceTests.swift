import CoreGraphics
import XCTest
@testable import PivotCore

final class AXWindowMutationServiceTests: XCTestCase {
    func testMoveFocusedWindowPreservesSizeWhenResizeIsUnsupported() throws {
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
                frame: CGRect(x: 700, y: 200, width: 900, height: 700),
                capabilities: AXWindowMutationCapabilities(canMove: true, canResize: false)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [source, destination]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        try service.moveFocusedWindow(in: .right)

        XCTAssertEqual(backend.setPositions.last?.0, WindowLayoutIdentity(pid: 42, axWindowID: "focused"))
        XCTAssertEqual(backend.setSizes.count, 0)
        XCTAssertEqual(backend.currentSnapshot.frame, CGRect(x: 1200, y: 0, width: 900, height: 700))
    }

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
        XCTAssertEqual(backend.currentSnapshot.frame, screen.visibleFrame)

        try service.restoreFocusedWindow()

        XCTAssertEqual(backend.setSizes.first?.0, identity)
        XCTAssertEqual(backend.setSizes.first?.1, screen.visibleFrame.size)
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
                frame: CGRect(x: 100, y: 120, width: 900, height: 700),
                capabilities: AXWindowMutationCapabilities(canMove: true, canResize: false)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(screens: [screen]),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: layoutStore
        )

        XCTAssertThrowsError(try service.maximizeFocusedWindow()) { error in
            XCTAssertEqual(
                error as? AXWindowMutationError,
                .unsupportedOperation(reason: "The focused window does not support resizing via Accessibility.")
            )
        }
        XCTAssertNil(layoutStore.restoreFrame(for: identity))
        XCTAssertTrue(backend.setPositions.isEmpty)
        XCTAssertTrue(backend.setSizes.isEmpty)
    }

    func testRestoreKeepsSavedFrameWhenResizeIsUnsupported() {
        let screen = makeScreen(id: "main", index: 1, name: "Main", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let identity = WindowLayoutIdentity(pid: 1, axWindowID: "focused")
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: identity,
                frame: CGRect(x: 10, y: 10, width: 300, height: 200),
                capabilities: AXWindowMutationCapabilities(canMove: true, canResize: false)
            )
        )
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
            XCTAssertEqual(
                error as? AXWindowMutationError,
                .unsupportedOperation(reason: "The focused window does not support resizing via Accessibility.")
            )
        }
        XCTAssertEqual(layoutStore.restoreFrame(for: identity), restoreFrame)
        XCTAssertTrue(backend.setPositions.isEmpty)
        XCTAssertTrue(backend.setSizes.isEmpty)
    }

    func testMoveConvertsCanonicalFrameBackToAccessibilityCoordinatesWhenWriting() throws {
        let builtIn = makeScreen(
            id: "built-in",
            index: 1,
            name: "Built-in",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        )
        let external = makeScreen(
            id: "external",
            index: 2,
            name: "External",
            frame: CGRect(x: -204, y: 900, width: 1920, height: 1080),
            visibleFrame: CGRect(x: -204, y: 900, width: 1920, height: 1080)
        )
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: WindowLayoutIdentity(pid: 42, axWindowID: "focused"),
                frame: CGRect(x: 100, y: -800, width: 960, height: 540)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(
                screens: [builtIn, external],
                accessibilityTopY: 900
            ),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        try service.moveFocusedWindow(in: .down)

        XCTAssertEqual(backend.setFrames.last?.0, WindowLayoutIdentity(pid: 42, axWindowID: "focused"))
        guard let movedFrame = backend.setFrames.last?.1 else {
            return XCTFail("Expected a moved frame")
        }
        XCTAssertEqual(movedFrame.origin.x, 152, accuracy: 0.001)
        XCTAssertEqual(movedFrame.origin.y, 186.6666666667, accuracy: 0.001)
        XCTAssertEqual(movedFrame.size.width, 960, accuracy: 0.001)
        XCTAssertEqual(movedFrame.size.height, 540, accuracy: 0.001)
    }

    func testSetFrameWritesAccessibilityCoordinatesWhenNeeded() throws {
        let builtIn = makeScreen(
            id: "built-in",
            index: 1,
            name: "Built-in",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        )
        let external = makeScreen(
            id: "external",
            index: 2,
            name: "External",
            frame: CGRect(x: -204, y: 900, width: 1920, height: 1080),
            visibleFrame: CGRect(x: -204, y: 900, width: 1920, height: 1080)
        )
        let backend = TestAXWindowMutationBackend(
            focusedWindow: AXWindowMutationSnapshot(
                identity: WindowLayoutIdentity(pid: 42, axWindowID: "focused"),
                frame: CGRect(x: 100, y: -800, width: 960, height: 540)
            )
        )
        let service = AXWindowMutationService(
            backend: backend,
            screenProvider: TestScreenProvider(
                screens: [builtIn, external],
                accessibilityTopY: 900
            ),
            displayGraphResolver: DisplayGraphResolver(),
            layoutStore: WindowLayoutStore()
        )

        let window = try XCTUnwrap(service.focusedWindowObject())
        try window.setFrame(CGRect(x: -104, y: 960, width: 960, height: 540))

        XCTAssertEqual(backend.setFrames.last?.0, WindowLayoutIdentity(pid: 42, axWindowID: "focused"))
        guard let writtenFrame = backend.setFrames.last?.1 else {
            return XCTFail("Expected a written frame")
        }
        XCTAssertEqual(writtenFrame.origin.x, -104, accuracy: 0.001)
        XCTAssertEqual(writtenFrame.origin.y, -600, accuracy: 0.001)
        XCTAssertEqual(writtenFrame.size.width, 960, accuracy: 0.001)
        XCTAssertEqual(writtenFrame.size.height, 540, accuracy: 0.001)
    }
}

private final class TestScreenProvider: ScreenProviding {
    let screens: [ScreenDescriptor]
    let accessibilityTopY: CGFloat?

    init(screens: [ScreenDescriptor], accessibilityTopY: CGFloat? = nil) {
        self.screens = screens
        self.accessibilityTopY = accessibilityTopY
    }

    func currentActiveScreen() -> ScreenDescriptor? {
        screens.first
    }

    func screen(for frame: CGRect?) -> ScreenDescriptor? {
        guard let frame else { return nil }
        var bestMatch: ScreenDescriptor?
        var bestArea: CGFloat = 0

        for screen in screens {
            let area = screen.frame.intersection(frame).area
            if area > bestArea {
                bestArea = area
                bestMatch = screen
            }
        }

        return bestMatch
    }

    func canonicalFrame(for frame: CGRect?) -> CGRect? {
        guard let frame else { return nil }
        if screen(for: frame) != nil {
            return frame
        }
        guard let accessibilityTopY else {
            return frame
        }

        let normalizedFrame = CGRect(
            x: frame.minX,
            y: accessibilityTopY - frame.maxY,
            width: frame.width,
            height: frame.height
        )

        if screen(for: normalizedFrame) != nil {
            return normalizedFrame
        }

        return frame
    }

    func accessibilityFrame(for frame: CGRect?) -> CGRect? {
        guard let frame else { return nil }
        guard let accessibilityTopY else {
            return frame
        }

        return CGRect(
            x: frame.minX,
            y: accessibilityTopY - frame.maxY,
            width: frame.width,
            height: frame.height
        )
    }

    func allScreens() -> [ScreenDescriptor] {
        screens
    }
}

private final class TestAXWindowMutationBackend: AXWindowMutationBackend {
    var currentSnapshot: AXWindowMutationSnapshot
    let focusedWindowError: AXWindowMutationError?
    var setPositionError: AXWindowMutationError?
    var setSizeError: AXWindowMutationError?
    private(set) var setPositions: [(WindowLayoutIdentity, CGPoint)] = []
    private(set) var setSizes: [(WindowLayoutIdentity, CGSize)] = []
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

    func snapshot(for identity: WindowLayoutIdentity) throws -> AXWindowMutationSnapshot? {
        if let focusedWindowError {
            throw focusedWindowError
        }
        guard currentSnapshot.identity == identity else {
            return nil
        }
        return currentSnapshot
    }

    func setPosition(_ position: CGPoint, for identity: WindowLayoutIdentity) throws {
        if let setPositionError {
            throw setPositionError
        }
        setPositions.append((identity, position))
        let frame = CGRect(origin: position, size: currentSnapshot.frame?.size ?? .zero)
        currentSnapshot = AXWindowMutationSnapshot(identity: identity, frame: frame, capabilities: currentSnapshot.capabilities)
        setFrames.append((identity, frame))
    }

    func setSize(_ size: CGSize, for identity: WindowLayoutIdentity) throws {
        if let setSizeError {
            throw setSizeError
        }
        setSizes.append((identity, size))
        let frame = CGRect(origin: currentSnapshot.frame?.origin ?? .zero, size: size)
        currentSnapshot = AXWindowMutationSnapshot(identity: identity, frame: frame, capabilities: currentSnapshot.capabilities)
        setFrames.append((identity, frame))
    }
}

private extension CGRect {
    var area: CGFloat {
        guard isNull == false, isEmpty == false else { return 0 }
        return width * height
    }
}
