import AppKit
import Carbon
import Foundation

protocol AppActivating: AnyObject {
    func activate(app: AppRecord) throws
}

enum AppActivationError: Error {
    case appUnavailable
}

final class AppActivationService: AppActivating {
    func activate(app: AppRecord) throws {
        guard let application = NSRunningApplication(processIdentifier: app.pid), application.isTerminated == false else {
            throw AppActivationError.appUnavailable
        }

        application.unhide()
        _ = application.activate(options: [.activateAllWindows])
        _ = sendReopenEvent(to: application.processIdentifier)
    }

    @discardableResult
    private func sendReopenEvent(to pid: pid_t) -> Bool {
        let target = NSAppleEventDescriptor(processIdentifier: pid)
        let event = NSAppleEventDescriptor.appleEvent(
            withEventClass: AEEventClass(kCoreEventClass),
            eventID: AEEventID(kAEReopenApplication),
            targetDescriptor: target,
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )

        do {
            _ = try event.sendEvent(options: [], timeout: 1)
            return true
        } catch {
            return false
        }
    }
}