import XCTest
@testable import ClipboardManagerAllInOne

/// Tests for `EmptyStateContent`, the pure model that backs the empty states
/// in both `QuickSwitcherView` and `SavedHistoryView`.
///
/// SwiftUI views cannot be hosted inside a SwiftPM unit test, so the
/// empty-state decision logic (which icon/title/subtitle to show) was pulled
/// out of the views into a value type. These tests pin the exact copy and the
/// search-vs-empty resolution so the two windows stay consistent and the
/// "empty data store" states are verifiable without rendering a view.
final class EmptyStateContentTests: XCTestCase {

    // MARK: - Quick Switcher empty session (no clipboard history)

    func testQuickSwitcherEmptySessionIconIsClipboardList() {
        XCTAssertEqual(EmptyStateContent.quickSwitcherEmptySession.systemImageName, "list.clipboard")
    }

    func testQuickSwitcherEmptySessionTitleIsFriendly() {
        XCTAssertEqual(EmptyStateContent.quickSwitcherEmptySession.title, "Nothing copied yet")
    }

    func testQuickSwitcherEmptySessionHasSubtitle() {
        XCTAssertNotNil(EmptyStateContent.quickSwitcherEmptySession.subtitle)
        XCTAssertTrue(
            EmptyStateContent.quickSwitcherEmptySession.subtitle?
                .contains("Start copying") ?? false,
            "Empty session subtitle should tell the user how to populate the list"
        )
    }

    // MARK: - Quick Switcher no search results

    func testQuickSwitcherNoSearchResultsUsesMagnifier() {
        let state = EmptyStateContent.quickSwitcherNoSearchResults(query: "xyz")
        XCTAssertEqual(state.systemImageName, "magnifyingglass")
    }

    func testQuickSwitcherNoSearchResultsEmbedsQuery() {
        let state = EmptyStateContent.quickSwitcherNoSearchResults(query: "meeting notes")
        XCTAssertTrue(state.title.contains("meeting notes"),
                      "No-results title should echo the query: \(state.title)")
    }

    func testQuickSwitcherNoSearchResultsHasNoSubtitle() {
        // The session no-results state pairs with the inline "Search Saved
        // History" affordance in the view, so it intentionally has no subtitle.
        let state = EmptyStateContent.quickSwitcherNoSearchResults(query: "x")
        XCTAssertNil(state.subtitle)
    }

    // MARK: - Saved History empty (no saved clips)

    func testSavedHistoryEmptyIconIsStar() {
        XCTAssertEqual(EmptyStateContent.savedHistoryEmpty.systemImageName, "star")
    }

    func testSavedHistoryEmptyTitleIsFriendly() {
        XCTAssertEqual(EmptyStateContent.savedHistoryEmpty.title, "No saved items yet")
    }

    /// The brief explicitly asks for guidance pointing at Cmd+S in the Quick
    /// Switcher as the way to populate Saved History.
    func testSavedHistoryEmptySubtitleMentionsCmdS() {
        let subtitle = EmptyStateContent.savedHistoryEmpty.subtitle ?? ""
        XCTAssertTrue(subtitle.contains("\u{2318}S"),
                      "Saved empty state should mention \u{2318}S: \(subtitle)")
    }

    func testSavedHistoryEmptySubtitleMentionsStar() {
        let subtitle = EmptyStateContent.savedHistoryEmpty.subtitle ?? ""
        XCTAssertTrue(subtitle.lowercased().contains("star"),
                      "Saved empty state should mention the star: \(subtitle)")
    }

    func testSavedHistoryEmptySubtitleMentionsQuickSwitcher() {
        let subtitle = EmptyStateContent.savedHistoryEmpty.subtitle ?? ""
        XCTAssertTrue(subtitle.contains("Quick Switcher"),
                      "Saved empty state should point at the Quick Switcher: \(subtitle)")
    }

    // MARK: - Saved History no search results

    func testSavedHistoryNoSearchResultsUsesMagnifier() {
        let state = EmptyStateContent.savedHistoryNoSearchResults(query: "abc")
        XCTAssertEqual(state.systemImageName, "magnifyingglass")
    }

    func testSavedHistoryNoSearchResultsEmbedsQuery() {
        let state = EmptyStateContent.savedHistoryNoSearchResults(query: "receipt")
        XCTAssertTrue(state.title.contains("receipt"))
    }

    func testSavedHistoryNoSearchResultsHasClearingSubtitle() {
        let state = EmptyStateContent.savedHistoryNoSearchResults(query: "x")
        XCTAssertNotNil(state.subtitle,
                        "Saved no-results should suggest clearing the search")
    }

    // MARK: - Typographic quotes (native feel)

    /// No-results titles should use curly quotes (\u{201C}\u{201D}), not straight
    /// quotes, for a polished native macOS feel.
    func testNoResultsTitlesUseTypographicQuotes() {
        let qs = EmptyStateContent.quickSwitcherNoSearchResults(query: "x")
        let sh = EmptyStateContent.savedHistoryNoSearchResults(query: "x")
        XCTAssertTrue(qs.title.contains("\u{201C}") && qs.title.contains("\u{201D}"))
        XCTAssertTrue(sh.title.contains("\u{201C}") && sh.title.contains("\u{201D}"))
    }

    // MARK: - resolve(_:noResultsState:searchText:)

    func testResolveReturnsEmptyStateWhenSearchIsBlank() {
        let state = EmptyStateContent.resolve(
            emptyState: .savedHistoryEmpty,
            noResultsState: EmptyStateContent.savedHistoryNoSearchResults(query:),
            searchText: ""
        )
        XCTAssertEqual(state, .savedHistoryEmpty)
    }

    func testResolveReturnsNoResultsWhenSearchHasText() {
        let state = EmptyStateContent.resolve(
            emptyState: .savedHistoryEmpty,
            noResultsState: EmptyStateContent.savedHistoryNoSearchResults(query:),
            searchText: "hello"
        )
        XCTAssertEqual(state, .savedHistoryNoSearchResults(query: "hello"))
    }

    /// Whitespace-only search must be treated as empty so the user does not see
    /// a misleading "no results" state when they have not actually typed anything.
    func testResolveTreatsWhitespaceOnlySearchAsEmpty() {
        let state = EmptyStateContent.resolve(
            emptyState: .quickSwitcherEmptySession,
            noResultsState: EmptyStateContent.quickSwitcherNoSearchResults(query:),
            searchText: "   \t\n "
        )
        XCTAssertEqual(state, .quickSwitcherEmptySession)
    }

    func testResolveTrimsQueryForNoResultsTitle() {
        let state = EmptyStateContent.resolve(
            emptyState: .quickSwitcherEmptySession,
            noResultsState: EmptyStateContent.quickSwitcherNoSearchResults(query:),
            searchText: "  padded  "
        )
        XCTAssertEqual(state, .quickSwitcherNoSearchResults(query: "padded"),
                       "Query should be trimmed before embedding in the title")
    }

    func testResolveSymmetryAcrossBothWindows() {
        // Both windows must resolve identically given the same (empty, text)
        // inputs — this is the consistency guarantee.
        let qs = EmptyStateContent.resolve(
            emptyState: .quickSwitcherEmptySession,
            noResultsState: EmptyStateContent.quickSwitcherNoSearchResults(query:),
            searchText: ""
        )
        let sh = EmptyStateContent.resolve(
            emptyState: .savedHistoryEmpty,
            noResultsState: EmptyStateContent.savedHistoryNoSearchResults(query:),
            searchText: ""
        )
        XCTAssertEqual(qs, .quickSwitcherEmptySession)
        XCTAssertEqual(sh, .savedHistoryEmpty)
        // The two empty states are distinct (different icons/titles) so the
        // windows stay self-consistent but not identical.
        XCTAssertNotEqual(qs, sh)
    }

    // MARK: - Equatable

    func testEqualContentsCompareEqual() {
        XCTAssertEqual(
            EmptyStateContent.quickSwitcherEmptySession,
            EmptyStateContent.quickSwitcherEmptySession
        )
    }

    func testDifferentQueriesProduceDifferentStates() {
        XCTAssertNotEqual(
            EmptyStateContent.quickSwitcherNoSearchResults(query: "a"),
            EmptyStateContent.quickSwitcherNoSearchResults(query: "b")
        )
    }

    func testEmptyStateWithSubtitleDifferFromNilSubtitle() {
        XCTAssertNotEqual(
            EmptyStateContent.savedHistoryEmpty,
            EmptyStateContent.savedHistoryNoSearchResults(query: "x")
        )
    }
}
