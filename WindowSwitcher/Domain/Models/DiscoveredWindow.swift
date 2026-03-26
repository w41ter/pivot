import CoreGraphics
import Foundation

struct DiscoveredWindow: Equatable, Hashable {
    let axWindowID: String
    let pid: pid_t
    let appName: String
    let bundleID: String?
    let title: String?
    let frame: CGRect?
    let isMinimized: Bool
}
