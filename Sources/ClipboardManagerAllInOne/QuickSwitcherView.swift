import SwiftUI

/// Quick Switcher: the primary clipboard history picker interface.
///
/// Hosted in an NSPanel via FloatingPanelController.
/// Keyboard-first: type to search, arrows to navigate, Return to select, Escape to close.
struct QuickSwitcherView: View {

    @ObservedObject var sessionStore: SessionHistoryStore
    let onSelect: (ClipboardEntry) -> Void
    let onDismiss: () -> Void

    private let searchService = SearchService()

    @State private var searchText = ""
    @State private var selection: UUID?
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
                TextField("Search clipboard history…", text: $searchText)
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
                EntryRow(entry: entry)
                    .tag(entry.id)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        onSelect(entry)
                    }
                    .onTapGesture {
                        selection = entry.id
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
                 : "No results for '\(searchText)'.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var footer: some View {
        HStack {
            Text("\(filteredEntries.count) item\(filteredEntries.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text("Return to copy · Esc to close")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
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
}

// MARK: - Entry Row

private struct EntryRow: View {
    let entry: ClipboardEntry

    var body: some View {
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
                    Text("·")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Text(entry.capturedAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
