import SwiftUI

/// Quick Switcher: the primary clipboard history picker interface.
///
/// Hosted in an NSPanel via FloatingPanelController.
/// Keyboard-first: type to search, arrows to navigate, Return to select, Escape to close.
/// Phase 6: star icon per row for explicit save/unsave. Cmd+S toggles the selected row.
struct QuickSwitcherView: View {

    @ObservedObject var sessionStore: SessionHistoryStore
    let footerHint: String
    let onSelect: (ClipboardEntry) -> Void
    let onDismiss: () -> Void

    /// Toggle save state for a session entry. Returns a short feedback message.
    let onToggleSave: (ClipboardEntry) -> String

    /// Open the Saved History window with a pre-filled query.
    let onSearchSaved: (String) -> Void

    /// Whether saved history is available (SwiftData). Hides star UI if not.
    let savedAvailable: Bool

    private let searchService = SearchService()

    @State private var searchText = ""
    @State private var selection: UUID?
    @State private var feedbackMessage: String?
    @State private var feedbackTask: Task<Void, Never>?
    @FocusState private var searchFieldFocused: Bool

    private var filteredEntries: [ClipboardEntry] {
        searchService.search(query: searchText, in: sessionStore.entries)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search clipboard history\u{2026}", text: $searchText)
                    .textFieldStyle(.plain)
                    .focused($searchFieldFocused)
                    .onSubmit {
                        handleReturn()
                    }
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor))

            Divider()

            // List or empty state
            if filteredEntries.isEmpty {
                emptyState
            } else {
                listView
            }

            Divider()

            // Footer
            footer
        }
        .frame(width: 420, height: 480)
        .background(Color(nsColor: .windowBackgroundColor))
        .focusable()
        .onAppear {
            searchFieldFocused = true
            if selection == nil {
                selection = filteredEntries.first?.id
            }
        }
        .onChange(of: searchText) { _, _ in
            selection = filteredEntries.first?.id
        }
        .onKeyPress(.escape) {
            onDismiss()
            return .handled
        }
        .onKeyPress(.return) {
            handleReturn()
            return .handled
        }
        .onKeyPress(keys: ["s"]) { keyPress in
            guard keyPress.modifiers.contains(.command) else { return .ignored }
            toggleSaveSelected()
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSelection(by: -1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(by: 1)
            return .handled
        }
    }

    // MARK: - Subviews

    private var listView: some View {
        ScrollViewReader { proxy in
            List(filteredEntries, selection: $selection) { entry in
                EntryRow(
                    entry: entry,
                    savedAvailable: savedAvailable,
                    onStarTap: { toggleSave(entry) }
                )
                    .tag(entry.id)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selection = entry.id
                        onSelect(entry)
                    }
            }
            .listStyle(.plain)
            .onChange(of: selection) { _, newValue in
                if let id = newValue {
                    withAnimation(.easeOut(duration: 0.1)) {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: searchText.isEmpty ? "list.clipboard" : "magnifyingglass")
                .font(.system(size: 32))
                .foregroundStyle(.tertiary)
            Text(searchText.isEmpty
                 ? "Nothing copied yet.\nStart copying and your history will appear here."
                 : "No session results for '\(searchText)'.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            // Phase 6: offer saved history search when there are no session results
            if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && savedAvailable {
                Button("Search Saved History\u{2026}") {
                    onSearchSaved(searchText)
                }
                .buttonStyle(.borderless)
                .font(.callout)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack {
            if let feedback = feedbackMessage {
                Text(feedback)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            } else {
                Text("\(filteredEntries.count) item\(filteredEntries.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(footerHint)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .animation(.easeInOut(duration: 0.2), value: feedbackMessage)
    }

    // MARK: - Keyboard Actions

    private func handleReturn() {
        if let selectedId = selection,
           let entry = filteredEntries.first(where: { $0.id == selectedId }) {
            onSelect(entry)
        } else if let first = filteredEntries.first {
            onSelect(first)
        }
    }

    private func moveSelection(by offset: Int) {
        guard !filteredEntries.isEmpty else { return }

        let currentIndex: Int
        if let selectedId = selection,
           let idx = filteredEntries.firstIndex(where: { $0.id == selectedId }) {
            currentIndex = idx
        } else {
            currentIndex = 0
        }

        let newIndex = min(max(currentIndex + offset, 0), filteredEntries.count - 1)
        selection = filteredEntries[newIndex].id
    }

    // MARK: - Save Toggle

    private func toggleSaveSelected() {
        guard let selectedId = selection,
              let entry = filteredEntries.first(where: { $0.id == selectedId }) else {
            return
        }
        toggleSave(entry)
    }

    private func toggleSave(_ entry: ClipboardEntry) {
        let message = onToggleSave(entry)
        showFeedback(message)
    }

    private func showFeedback(_ message: String) {
        feedbackTask?.cancel()
        withAnimation {
            feedbackMessage = message
        }
        feedbackTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled {
                await MainActor.run {
                    withAnimation {
                        feedbackMessage = nil
                    }
                }
            }
        }
    }
}

// MARK: - Entry Row

private struct EntryRow: View {
    let entry: ClipboardEntry
    let savedAvailable: Bool
    let onStarTap: () -> Void

    private var isSaved: Bool { entry.savedEntryID != nil }

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.preview.title)
                    .font(.body)
                    .lineLimit(2)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    if let appName = entry.source.displayName {
                        Text(appName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\u{00B7}")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    Text(entry.capturedAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if savedAvailable {
                Button(action: onStarTap) {
                    Image(systemName: isSaved ? "star.fill" : "star")
                        .font(.caption)
                        .foregroundStyle(isSaved ? .yellow : .secondary)
                }
                .buttonStyle(.plain)
                .help(isSaved ? "Remove from Saved" : "Save to Saved History")
            }
        }
        .padding(.vertical, 4)
    }
}
