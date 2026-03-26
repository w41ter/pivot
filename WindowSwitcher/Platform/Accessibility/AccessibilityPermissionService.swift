@preconcurrency import ApplicationServices
import Foundation

protocol PermissionChecking: AnyObject {
    func accessibilityStatus() -> AccessibilityStatus
    func requestAccessibilityPermission()
}

final class AccessibilityPermissionService: PermissionChecking {
    private var didRequestPromptThisSession = false

    func accessibilityStatus() -> AccessibilityStatus {
        if AXIsProcessTrusted() {
            return .authorized
        }

        // The Accessibility APIs do not expose a durable "not determined" state.
        // For the MVP prompt flow, treat the pre-prompt session state as not determined,
        // then move to denied after the app has attempted to prompt once.
        return didRequestPromptThisSession ? .denied : .notDetermined
    }

    func requestAccessibilityPermission() {
        guard AXIsProcessTrusted() == false else { return }
        guard didRequestPromptThisSession == false else {
            AppLogger.platform.info("Accessibility permission prompt skipped because it already ran in this session")
            return
        }

        didRequestPromptThisSession = true

        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as NSString
        let options = [promptKey: true] as CFDictionary
        let isTrusted = AXIsProcessTrustedWithOptions(options)

        AppLogger.platform.info("Accessibility permission prompt requested; trusted=\(isTrusted, privacy: .public)")
    }
}
