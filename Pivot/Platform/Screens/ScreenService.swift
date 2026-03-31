import AppKit
import CoreGraphics
import Foundation

protocol ScreenProviding: AnyObject {
    func currentActiveScreen() -> ScreenDescriptor?
    func screen(for frame: CGRect?) -> ScreenDescriptor?
    func canonicalFrame(for frame: CGRect?) -> CGRect?
    func accessibilityFrame(for frame: CGRect?) -> CGRect?
    func allScreens() -> [ScreenDescriptor]
}

final class ScreenService: ScreenProviding {
    func currentActiveScreen() -> ScreenDescriptor? {
        if let mainScreen = NSScreen.main {
            return descriptor(for: mainScreen, at: NSScreen.screens.firstIndex(of: mainScreen) ?? 0)
        }

        let mouseLocation = NSEvent.mouseLocation
        return allScreens().first(where: { $0.frame.contains(mouseLocation) })
    }

    func screen(for frame: CGRect?) -> ScreenDescriptor? {
        guard let frame else { return nil }
        let screens = allScreens()
        return bestMatch(for: frame, among: screens, accessibilityTopY: accessibilityReferenceTopY(for: screens))
    }

    func canonicalFrame(for frame: CGRect?) -> CGRect? {
        guard let frame else { return nil }
        let screens = allScreens()

        if bestIntersectionMatch(for: frame, among: screens) != nil {
            return frame
        }

        guard let accessibilityTopY = accessibilityReferenceTopY(for: screens) else {
            return frame
        }

        let normalizedFrame = normalizedAccessibilityFrame(frame, accessibilityTopY: accessibilityTopY)
        if bestIntersectionMatch(for: normalizedFrame, among: screens) != nil {
            return normalizedFrame
        }

        return frame
    }

    func accessibilityFrame(for frame: CGRect?) -> CGRect? {
        guard let frame else { return nil }
        guard let accessibilityTopY = accessibilityReferenceTopY(for: allScreens()) else {
            return frame
        }

        return CGRect(
            x: frame.minX,
            y: accessibilityTopY - frame.maxY,
            width: frame.width,
            height: frame.height
        )
    }

    func bestMatch(
        for frame: CGRect,
        among screens: [ScreenDescriptor],
        accessibilityTopY: CGFloat? = nil
    ) -> ScreenDescriptor? {
        if let rawMatch = bestIntersectionMatch(for: frame, among: screens) {
            return rawMatch
        }

        if let accessibilityTopY {
            let normalizedFrame = normalizedAccessibilityFrame(frame, accessibilityTopY: accessibilityTopY)
            return bestIntersectionMatch(for: normalizedFrame, among: screens)
        }

        return nil
    }

    private func bestIntersectionMatch(for frame: CGRect, among screens: [ScreenDescriptor]) -> ScreenDescriptor? {
        var bestMatch: ScreenDescriptor?
        var bestIntersectionArea: CGFloat = 0

        for screen in screens {
            let intersection = screen.frame.intersection(frame)
            guard intersection.isNull == false, intersection.isEmpty == false else {
                continue
            }

            let area = intersection.width * intersection.height
            if area > bestIntersectionArea {
                bestIntersectionArea = area
                bestMatch = screen
            }
        }

        return bestMatch
    }

    private func normalizedAccessibilityFrame(_ frame: CGRect, accessibilityTopY: CGFloat) -> CGRect {
        // Accessibility window positions can be reported with a top-left origin.
        // On macOS the reference top edge is the screen that contains the global origin.
        return CGRect(
            x: frame.minX,
            y: accessibilityTopY - frame.maxY,
            width: frame.width,
            height: frame.height
        )
    }

    private func accessibilityReferenceTopY(for screens: [ScreenDescriptor]) -> CGFloat? {
        if let originScreen = screens.first(where: { $0.frame.contains(CGPoint.zero) }) {
            return originScreen.frame.maxY
        }

        return NSScreen.main?.frame.maxY
    }

    func allScreens() -> [ScreenDescriptor] {
        NSScreen.screens.enumerated().map { index, screen in
            descriptor(for: screen, at: index)
        }
    }

    private func descriptor(for screen: NSScreen, at index: Int) -> ScreenDescriptor {
        let screenNumber = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue
            ?? "screen-\(index)"

        return ScreenDescriptor(
            id: screenNumber,
            index: index + 1,
            name: screen.localizedName,
            frame: screen.frame,
            visibleFrame: screen.visibleFrame
        )
    }
}
