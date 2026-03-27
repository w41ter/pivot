import CoreGraphics
import Foundation

struct WindowLayoutIdentity: Equatable, Hashable, Sendable {
    let pid: pid_t
    let axWindowID: String

    init(pid: pid_t, axWindowID: String) {
        self.pid = pid
        self.axWindowID = axWindowID
    }

    init(window: WindowPlatformReference) {
        self.init(pid: window.pid, axWindowID: window.axWindowID)
    }
}

protocol WindowLayoutStoring: AnyObject {
    func recordRestoreFrame(_ frame: CGRect, for identity: WindowLayoutIdentity)
    func restoreFrame(for identity: WindowLayoutIdentity) -> CGRect?
    func takeRestoreFrame(for identity: WindowLayoutIdentity) -> CGRect?
    func clearRestoreFrame(for identity: WindowLayoutIdentity)
    func purge(excluding activeIdentities: Set<WindowLayoutIdentity>)
}

final class WindowLayoutStore: WindowLayoutStoring {
    private var restoreFrames: [WindowLayoutIdentity: CGRect] = [:]

    func recordRestoreFrame(_ frame: CGRect, for identity: WindowLayoutIdentity) {
        restoreFrames[identity] = frame
    }

    func restoreFrame(for identity: WindowLayoutIdentity) -> CGRect? {
        restoreFrames[identity]
    }

    func takeRestoreFrame(for identity: WindowLayoutIdentity) -> CGRect? {
        restoreFrames.removeValue(forKey: identity)
    }

    func clearRestoreFrame(for identity: WindowLayoutIdentity) {
        restoreFrames.removeValue(forKey: identity)
    }

    func purge(excluding activeIdentities: Set<WindowLayoutIdentity>) {
        restoreFrames = restoreFrames.filter { activeIdentities.contains($0.key) }
    }
}
