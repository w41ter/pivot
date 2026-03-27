import CoreGraphics
import Foundation

struct ScreenDescriptor: Equatable, Hashable {
    let id: String
    let index: Int
    let name: String
    let frame: CGRect
    let visibleFrame: CGRect

    init(
        id: String,
        index: Int,
        name: String,
        frame: CGRect,
        visibleFrame: CGRect? = nil
    ) {
        self.id = id
        self.index = index
        self.name = name
        self.frame = frame
        self.visibleFrame = visibleFrame ?? frame
    }
}
