import CoreGraphics
import XCTest
@testable import WindowSwitcherCore

final class DisplayGraphResolverTests: XCTestCase {
    private let resolver = DisplayGraphResolver()

    func testResolvesHorizontalNeighborByDirection() {
        let left = makeScreen(id: "left", index: 1, name: "Left", frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        let center = makeScreen(id: "center", index: 2, name: "Center", frame: CGRect(x: 1000, y: 0, width: 1000, height: 800))
        let right = makeScreen(id: "right", index: 3, name: "Right", frame: CGRect(x: 2000, y: 0, width: 1000, height: 800))

        XCTAssertEqual(resolver.neighboringScreen(from: center, direction: .left, screens: [left, center, right]), left)
        XCTAssertEqual(resolver.neighboringScreen(from: center, direction: .right, screens: [left, center, right]), right)
    }

    func testResolvesVerticalNeighborByDirection() {
        let bottom = makeScreen(id: "bottom", index: 1, name: "Bottom", frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        let top = makeScreen(id: "top", index: 2, name: "Top", frame: CGRect(x: 0, y: 900, width: 1440, height: 900))

        XCTAssertEqual(resolver.neighboringScreen(from: bottom, direction: .up, screens: [bottom, top]), top)
        XCTAssertEqual(resolver.neighboringScreen(from: top, direction: .down, screens: [bottom, top]), bottom)
    }

    func testPrefersGreaterOverlapBeforeOffsetInLShapedLayout() {
        let source = makeScreen(id: "source", index: 1, name: "Source", frame: CGRect(x: 1000, y: 0, width: 1000, height: 1000))
        let alignedLeft = makeScreen(id: "aligned", index: 2, name: "Aligned", frame: CGRect(x: 0, y: 100, width: 1000, height: 800))
        let cornerLeft = makeScreen(id: "corner", index: 3, name: "Corner", frame: CGRect(x: 0, y: 820, width: 1000, height: 700))

        let result = resolver.neighboringScreen(from: source, direction: .left, screens: [source, alignedLeft, cornerLeft])

        XCTAssertEqual(result, alignedLeft)
    }

    func testReturnsNilWhenNoNeighborExistsInDirection() {
        let only = makeScreen(id: "only", index: 1, name: "Only", frame: CGRect(x: 0, y: 0, width: 1440, height: 900))
        let below = makeScreen(id: "below", index: 2, name: "Below", frame: CGRect(x: 0, y: -900, width: 1440, height: 900))

        XCTAssertNil(resolver.neighboringScreen(from: only, direction: .up, screens: [only, below]))
    }

    func testChoosesNearestCandidateInIrregularLayout() {
        let source = makeScreen(id: "source", index: 1, name: "Source", frame: CGRect(x: 0, y: 0, width: 1000, height: 1000))
        let nearRight = makeScreen(id: "near", index: 2, name: "Near", frame: CGRect(x: 1000, y: 200, width: 700, height: 700))
        let farRight = makeScreen(id: "far", index: 3, name: "Far", frame: CGRect(x: 1900, y: 0, width: 1000, height: 1000))

        XCTAssertEqual(resolver.neighboringScreen(from: source, direction: .right, screens: [source, nearRight, farRight]), nearRight)
    }

    func testBreaksFullyTiedCandidatesByScreenIndex() {
        let source = makeScreen(id: "source", index: 5, name: "Source", frame: CGRect(x: 1000, y: 0, width: 1000, height: 1000))
        let lowerIndex = makeScreen(id: "lower", index: 1, name: "Lower", frame: CGRect(x: 0, y: 0, width: 1000, height: 1000))
        let higherIndex = makeScreen(id: "higher", index: 3, name: "Higher", frame: CGRect(x: 0, y: 0, width: 1000, height: 1000))

        XCTAssertEqual(
            resolver.neighboringScreen(from: source, direction: .left, screens: [source, higherIndex, lowerIndex]),
            lowerIndex
        )
    }
}
