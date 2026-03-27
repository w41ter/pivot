import Foundation

enum ActivationResult: Equatable {
    case success
    case permissionDenied
    case targetNotFound
    case appActivationFailed
    case windowRaiseFailed
    case focusVerificationFailed
    case unknown(String)
}
