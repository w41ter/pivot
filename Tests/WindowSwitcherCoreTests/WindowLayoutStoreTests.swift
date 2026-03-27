import CoreGraphics
import XCTest
@testable import WindowSwitcherCore

final class WindowLayoutStoreTests: XCTestCase {
    func testStoreReadsAndClearsFrameByStableIdentity() {
        let store = WindowLayoutStore()
        let frame = CGRect(x: 10, y: 20, width: 640, height: 480)
        let identity = WindowLayoutIdentity(pid: 42, axWindowID: "window-a")

        store.recordRestoreFrame(frame, for: identity)

        XCTAssertEqual(store.restoreFrame(for: identity), frame)
        XCTAssertEqual(store.takeRestoreFrame(for: identity), frame)
        XCTAssertNil(store.restoreFrame(for: identity))
    }

    func testStoreDoesNotLeakFramesAcrossDifferentWindows() {
        let store = WindowLayoutStore()
        let first = WindowLayoutIdentity(pid: 42, axWindowID: "window-a")
        let second = WindowLayoutIdentity(pid: 42, axWindowID: "window-b")

        store.recordRestoreFrame(CGRect(x: 1, y: 2, width: 3, height: 4), for: first)

        XCTAssertNil(store.restoreFrame(for: second))
    }

    func testPurgeRemovesInactiveWindows() {
        let store = WindowLayoutStore()
        let kept = WindowLayoutIdentity(pid: 1, axWindowID: "keep")
        let removed = WindowLayoutIdentity(pid: 2, axWindowID: "drop")

        store.recordRestoreFrame(CGRect(x: 0, y: 0, width: 100, height: 100), for: kept)
        store.recordRestoreFrame(CGRect(x: 10, y: 10, width: 50, height: 50), for: removed)

        store.purge(excluding: [kept])

        XCTAssertNotNil(store.restoreFrame(for: kept))
        XCTAssertNil(store.restoreFrame(for: removed))
    }
}
