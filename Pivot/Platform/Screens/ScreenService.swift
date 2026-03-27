import AppKit
import CoreGraphics
import Foundation

protocol ScreenProviding: AnyObject {
    func currentActiveScreen() -> ScreenDescriptor?
    func screen(for frame: CGRect?) -> ScreenDescriptor?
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

        var bestMatch: ScreenDescriptor?
        var bestIntersectionArea: CGFloat = 0

        for screen in allScreens() {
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
