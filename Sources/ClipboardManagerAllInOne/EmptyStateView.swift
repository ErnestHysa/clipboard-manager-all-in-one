import SwiftUI

/// Pure, testable model for empty-state messaging across the app's list views.
///
/// Empty-state copy lived inline inside SwiftUI views (`QuickSwitcherView`,
/// `SavedHistoryView`), which made it impossible to unit-test in a SwiftPM
/// package — SwiftUI views cannot be hosted there. Pulling the decision logic
/// (which icon / title / subtitle to show) into a value type lets the copy be
/// pinned down by tests and keeps both windows visually consistent.
struct EmptyStateContent: Equatable {
    let systemImageName: String
    let title: String
    let subtitle: String?

    // MARK: - Quick Switcher (in-memory session history)

    /// Shown when the session history is empty and the search field is blank.
    static let quickSwitcherEmptySession = EmptyStateContent(
        systemImageName: "list.clipboard",
        title: "Nothing copied yet",
        subtitle: "Start copying and your history will appear here."
    )

    /// Shown when a search returned no in-session results.
    static func quickSwitcherNoSearchResults(query: String) -> EmptyStateContent {
        EmptyStateContent(
            systemImageName: "magnifyingglass",
            title: "No session results for \u{201C}\(query)\u{201D}",
            subtitle: nil
        )
    }

    // MARK: - Saved History

    /// Shown when saved history is empty and the search field is blank.
    static let savedHistoryEmpty = EmptyStateContent(
        systemImageName: "star",
        title: "No saved items yet",
        subtitle: "Press \u{2318}S in the Quick Switcher, or click the star, to save a clip."
    )

    /// Shown when a search returned no saved results.
    static func savedHistoryNoSearchResults(query: String) -> EmptyStateContent {
        EmptyStateContent(
            systemImageName: "magnifyingglass",
            title: "No saved results for \u{201C}\(query)\u{201D}",
            subtitle: "Try a different search, or clear the field to see all saved items."
        )
    }

    /// Resolve the empty state for a list from the current search text.
    /// A blank/whitespace-only query yields the "empty list" state; anything
    /// else yields the "no search results" state. Shared by both windows.
    static func resolve(emptyState: EmptyStateContent,
                        noResultsState: (String) -> EmptyStateContent,
                        searchText: String) -> EmptyStateContent {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? emptyState : noResultsState(trimmed)
    }
}

/// Shared empty-state view. Renders an SF Symbol, a title, and an optional
/// subtitle using standard semantic styling so both the Quick Switcher and the
/// Saved History window look identical when empty. Uses semantic colors
/// (`.secondary`) so it adapts to Light and Dark modes automatically.
struct EmptyStateView: View {

    let content: EmptyStateContent

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: content.systemImageName)
                .font(.system(size: 32))
                .foregroundStyle(.tertiary)
            Text(content.title)
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let subtitle = content.subtitle {
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
