import CoreGraphics
import XCTest
@testable import PivotCore

final class OverlayHostLayoutCoordinatorTests: XCTestCase {
    func testVisibilityChangeDoesNotRequestLayoutWithoutMeasuredContent() {
        var coordinator = OverlayHostLayoutCoordinator()

        let command = coordinator.visibilityDidChange(isVisible: true)

        XCTAssertNil(command)
    }

    func testStateChangeDoesNotRequestLayout() {
        var coordinator = OverlayHostLayoutCoordinator()

        let command = coordinator.stateDidChange()

        XCTAssertNil(command)
    }

    func testMeasuredContentRequestsLayoutWhenVisible() {
        var coordinator = OverlayHostLayoutCoordinator()
        _ = coordinator.visibilityDidChange(isVisible: true)

        let command = coordinator.contentLayoutDidChange(
            measuredSize: CGSize(width: 540, height: 398)
        )

        XCTAssertEqual(command, .reposition(size: CGSize(width: 540, height: 398)))
    }

    func testMeasuredContentUpdatesCachedSizeBeforeShowing() {
        var coordinator = OverlayHostLayoutCoordinator()

        let preShowCommand = coordinator.contentLayoutDidChange(
            measuredSize: CGSize(width: 540, height: 398)
        )
        XCTAssertNil(preShowCommand)

        let showCommand = coordinator.visibilityDidChange(isVisible: true)

        XCTAssertEqual(showCommand, .reposition(size: CGSize(width: 540, height: 398)))
    }

    func testRepeatedMeasurementsOnlyRepositionOnSizeChange() {
        var coordinator = OverlayHostLayoutCoordinator()
        _ = coordinator.visibilityDidChange(isVisible: true)

        let first = coordinator.contentLayoutDidChange(
            measuredSize: CGSize(width: 540, height: 398)
        )
        let second = coordinator.contentLayoutDidChange(
            measuredSize: CGSize(width: 540, height: 398)
        )
        let third = coordinator.contentLayoutDidChange(
            measuredSize: CGSize(width: 540, height: 430)
        )

        XCTAssertEqual(first, .reposition(size: CGSize(width: 540, height: 398)))
        XCTAssertNil(second)
        XCTAssertEqual(third, .reposition(size: CGSize(width: 540, height: 430)))
    }
}
