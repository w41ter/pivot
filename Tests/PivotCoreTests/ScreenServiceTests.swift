import CoreGraphics
import XCTest
@testable import PivotCore

final class ScreenServiceTests: XCTestCase {
    private let service = ScreenService()

    func testBestMatchUsesRawScreenCoordinatesWhenFrameAlreadyIntersects() {
        let builtIn = makeScreen(
            id: "built-in",
            index: 1,
            name: "Built-in",
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982)
        )
        let external = makeScreen(
            id: "external",
            index: 2,
            name: "External",
            frame: CGRect(x: 1512, y: 0, width: 1728, height: 1117)
        )

        let result = service.bestMatch(
            for: CGRect(x: 1700, y: 120, width: 900, height: 700),
            among: [builtIn, external]
        )

        XCTAssertEqual(result, external)
    }

    func testBestMatchFallsBackToAccessibilityTopLeftCoordinates() {
        let builtIn = makeScreen(
            id: "built-in",
            index: 1,
            name: "Built-in",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        )
        let external = makeScreen(
            id: "external",
            index: 2,
            name: "External",
            frame: CGRect(x: -204, y: 900, width: 1920, height: 1080)
        )

        // This mirrors the real layout observed on the current machine: the external display
        // sits above the built-in panel, while the window server reports Y from the main
        // screen's top edge.
        let result = service.bestMatch(
            for: CGRect(x: -204, y: -1050, width: 1920, height: 1050),
            among: [builtIn, external],
            accessibilityTopY: 900
        )

        XCTAssertEqual(result, external)
    }

    func testCanonicalFrameNormalizesAccessibilityTopLeftCoordinates() {
        let builtIn = makeScreen(
            id: "built-in",
            index: 1,
            name: "Built-in",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        )
        let external = makeScreen(
            id: "external",
            index: 2,
            name: "External",
            frame: CGRect(x: -204, y: 900, width: 1920, height: 1080)
        )

        let result = service.canonicalFrame(
            for: CGRect(x: -204, y: -1050, width: 1920, height: 1050),
            among: [builtIn, external],
            accessibilityTopY: 900
        )

        XCTAssertEqual(result, CGRect(x: -204, y: 900, width: 1920, height: 1050))
    }
}

private extension ScreenService {
    func canonicalFrame(
        for frame: CGRect,
        among screens: [ScreenDescriptor],
        accessibilityTopY: CGFloat? = nil
    ) -> CGRect? {
        if bestMatch(for: frame, among: screens, accessibilityTopY: nil) != nil {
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

        if bestMatch(for: normalizedFrame, among: screens, accessibilityTopY: nil) != nil {
            return normalizedFrame
        }

        return frame
    }
}
