import Foundation

/// The user-initiated actions a Quick Switcher row can perform.
///
/// Phase 8A introduces this enum so that the row's click targets are
/// independent. A primary action (copy or paste, depending on mode) is
/// dispatched separately from the save toggle. Wiring primary and save
/// through the same callback was the source of the star-click bug:
/// when the row container's tap gesture fired underneath the star
/// button, the primary action ran in addition to the save action,
/// triggering an unintended paste.
///
/// `performPrimary` and `toggleSaved` must be wired to distinct handlers
/// in the coordinator so that toggling saved state can never trigger a
/// paste or copy.
enum QuickSwitcherRowAction {
    /// The user activated the row body (click on the main content area,
    /// or pressed Return on a selected row). Triggers the copy or
    /// direct-paste flow depending on settings.
    case performPrimary(ClipboardEntry)

    /// The user activated the star/save control (clicked the star, or
    /// pressed Cmd+S on a selected row). Toggles saved state only —
    /// never performs a primary action, never closes the panel.
    case toggleSaved(ClipboardEntry)

    /// The user picked "Delete from Current Session" from the row's
    /// context menu. Removes the entry from the in-memory session.
    /// Does NOT delete any saved record.
    case deleteFromSession(ClipboardEntry)

    /// The user picked "Remove from Saved History" from the row's
    /// context menu. Removes the persistent record only if one exists.
    /// Does NOT perform a primary action, does NOT close the panel.
    case removeSaved(ClipboardEntry)
}

// MARK: - User-facing feedback messages

extension QuickSwitcherRowAction {
    /// Short UI message shown in the footer after the action runs.
    /// Used to drive the transient feedback in QuickSwitcherView.
    var feedbackMessage: String? {
        switch self {
        case .performPrimary, .deleteFromSession:
            return nil
        case .toggleSaved:
            return "Saved"
        case .removeSaved:
            return "Removed from Saved"
        }
    }
}
