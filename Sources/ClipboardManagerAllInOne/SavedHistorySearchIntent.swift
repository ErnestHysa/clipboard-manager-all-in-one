import Foundation

/// A pure, SwiftUI-independent value type representing the user's intent to
/// escalate the current Quick Switcher query into a full Saved History search.
///
/// **Phase 18C.** Before this, the only way to reach Saved History from the
/// Quick Switcher was a `Button("Search Saved History…")` buried in the
/// empty-state view, gated on the session search returning *zero* results.
/// That meant a user could not escalate a query that still had session matches,
/// and the affordance had no keyboard equivalent and no hover feedback.
///
/// `SavedHistorySearchIntent` makes the intent first-class and testable without
/// instantiating SwiftUI:
///
///   - `query` is the trimmed query to pre-seed the Saved History search bar
///     with (so the user does not retype it).
///   - `notification` packages the query into a `Notification` under
///     `.quickSwitcherRequestSavedHistory`, which `FloatingPanelController`
///     observes and routes to `AppCoordinator.showSavedHistory(query:)` — the
///     existing path that brings the Saved History window front and pre-fills
///     its search field.
///   - `shouldOffer(query:isSavedHistoryAvailable:)` is the SwiftUI-free
///     decision the view and the `Cmd+Return` handler both consult, so the
///     "is this query eligible to escalate?" rule lives in one place and is
///     unit-tested directly.
///
/// Routing through a notification (rather than a closure on the view) keeps
/// the cross-window handoff observable: a test builds the intent and asserts
/// `userInfo["query"]`, with no view controller or AppKit window required.
struct SavedHistorySearchIntent {

    /// The trimmed query to pre-seed the Saved History search bar with.
    let query: String

    init(query: String) {
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The notification posted to escalate the query into Saved History.
    /// Carries the (trimmed) query in `userInfo["query"]`.
    var notification: Notification {
        Notification(
            name: .quickSwitcherRequestSavedHistory,
            object: nil,
            userInfo: ["query": query]
        )
    }

    /// Posts `notification` to the default `NotificationCenter`. Convenience
    /// for the view's tap / keyboard handlers.
    func post() {
        NotificationCenter.default.post(notification)
    }

    // MARK: - Eligibility

    /// Whether the current state should offer the "search Saved History"
    /// escalation. The rule is deliberately simple and lives here so the
    /// tappable row, the `Cmd+Return` handler, and tests all agree:
    ///
    ///   - Saved History must be available (the store initialized), AND
    ///   - the query must be non-blank after trimming (no point escalating
    ///     an empty query — Saved History would just show everything).
    ///
    /// Note: this is *independent* of whether the session list is empty. The
    /// Phase 18C UX win is that escalation is offered for *any* non-blank
    /// query, so a user who typed "receipt" and sees session matches can still
    /// jump to Saved History without clearing the field first.
    static func shouldOffer(
        query: String,
        isSavedHistoryAvailable: Bool
    ) -> Bool {
        guard isSavedHistoryAvailable else { return false }
        return !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Convenience: is *this* intent eligible to be offered/posted?
    var isEligible: Bool {
        !query.isEmpty
    }
}

