import Foundation

/// Typed errors for clipboard operations.
enum ClipboardError: Error, Equatable {
    case pasteboardAccessDenied
    case pasteboardReadFailed
    case unsupportedPasteboardType
    case sourceAppExcluded
    case transientOrConcealed
    case binaryTooLarge
    case sessionCacheLimitExceeded
    case storageWriteFailed
    case accessibilityNotTrusted
    case previousAppUnavailable
    case hotKeyRegistrationFailed
}
