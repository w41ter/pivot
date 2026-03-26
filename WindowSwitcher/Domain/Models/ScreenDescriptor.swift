import CoreGraphics
import Foundation

struct ScreenDescriptor: Equatable, Hashable {
    let id: String
    let index: Int
    let name: String
    let frame: CGRect
}
