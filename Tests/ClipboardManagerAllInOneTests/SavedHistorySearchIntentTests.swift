import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for `SavedHistorySearchIntent` and the Quick Switcher → Saved History
/// cross-window escalation (Phase 18C — UX Polish).
///
/// The intent is a pure, SwiftUI-independent value type so the whole UX
/// contract (trimming, notification payload, eligibility rule) is testable
/// without instantiating a view or a window controller.
@MainActor
final class SavedHistorySearchIntentTests: XCTestCase {

    // MARK: - Construction / trimming

    func testTrimsLeadingAndTrailingWhitespace() {
        let intent = SavedHistorySearchIntent(query: "   receipt pdf   ")
        XCTAssertEqual(intent.query, "receipt pdf")
    }

    func testCollapsesInternalWhitespaceIsPreserved() {
        // Trimming only affects the ends; internal whitespace is kept so the
        // Saved History search bar receives the user's exact multi-word query.
        let intent = SavedHistorySearchIntent(query: "receipt   pdf")
        XCTAssertEqual(intent.query, "receipt   pdf")
    }

    func testWhitespaceOnlyQueryBecomesEmpty() {
        let intent = SavedHistorySearchIntent(query: "   \n\t  ")
        XCTAssertEqual(intent.query, "")
    }

    // MARK: - Notification payload

    func testNotificationUsesCorrectName() {
        let intent = SavedHistorySearchIntent(query: "receipt")
        XCTAssertEqual(intent.notification.name, .quickSwitcherRequestSavedHistory)
    }

    func testNotificationCarriesQueryInUserInfo() {
        let intent = SavedHistorySearchIntent(query: "receipt pdf")
        XCTAssertEqual(intent.notification.userInfo?["query"] as? String, "receipt pdf")
    }

    func testNotificationCarriesTrimmedQueryInUserInfo() {
        let intent = SavedHistorySearchIntent(query: "   receipt   ")
        XCTAssertEqual(intent.notification.userInfo?["query"] as? String, "receipt")
    }

    func testNotificationNameMatchesRoutingContract() {
        // The notification name string must match what FloatingPanelController
        // observes. Pinning the raw value guards against an accidental rename
        // that would silently break the cross-window handoff.
        XCTAssertEqual(
            Notification.Name.quickSwitcherRequestSavedHistory.rawValue,
            "QuickSwitcherRequestSavedHistory"
        )
    }

    // MARK: - Eligibility rule (shared by the tappable row + Cmd+Return)

    func testShouldOfferTrueWhenAvailableAndNonBlank() {
        XCTAssertTrue(
            SavedHistorySearchIntent.shouldOffer(
                query: "receipt", isSavedHistoryAvailable: true
            )
        )
    }

    func testShouldOfferFalseWhenSavedHistoryUnavailable() {
        XCTAssertFalse(
            SavedHistorySearchIntent.shouldOffer(
                query: "receipt", isSavedHistoryAvailable: false
            )
        )
    }

    func testShouldOfferFalseWhenQueryBlank() {
        XCTAssertFalse(
            SavedHistorySearchIntent.shouldOffer(
                query: "", isSavedHistoryAvailable: true
            )
        )
    }

    func testShouldOfferFalseWhenQueryWhitespaceOnly() {
        XCTAssertFalse(
            SavedHistorySearchIntent.shouldOffer(
                query: "   \n  ", isSavedHistoryAvailable: true
            )
        )
    }

    func testShouldOfferTrueWhenQueryNonBlankRegardlessOfLeadingWhitespace() {
        // The rule trims before the emptiness check, so "   x" still offers.
        XCTAssertTrue(
            SavedHistorySearchIntent.shouldOffer(
                query: "   x", isSavedHistoryAvailable: true
            )
        )
    }

    // MARK: - isEligible (instance convenience)

    func testIsEligibleTrueForNonBlankQuery() {
        XCTAssertTrue(SavedHistorySearchIntent(query: "receipt").isEligible)
    }

    func testIsEligibleFalseForBlankQuery() {
        XCTAssertFalse(SavedHistorySearchIntent(query: "  ").isEligible)
    }

    // MARK: - Routing is observable (no view required)

    /// Posting the intent's notification is observable by any observer of
    /// `.quickSwitcherRequestSavedHistory`. This is the contract
    /// `FloatingPanelController` relies on. Verified without instantiating
    /// the controller: a plain observer captures the payload.
    func testPostingIntentDeliversQueryToObserver() {
        var receivedQuery: String?
        let observer = NotificationCenter.default.addObserver(
            forName: .quickSwitcherRequestSavedHistory,
            object: nil,
            queue: .main
        ) { notification in
            receivedQuery = notification.userInfo?["query"] as? String
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        SavedHistorySearchIntent(query: "quarterly report").post()

        // The observer closure runs synchronously on `.main` for a default
        // center post, so the value is set by the time we assert.
        XCTAssertEqual(receivedQuery, "quarterly report")
    }
}
