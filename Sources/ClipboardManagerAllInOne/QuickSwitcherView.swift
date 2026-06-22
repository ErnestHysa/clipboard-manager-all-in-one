import SwiftUI
import AppKit

/// Quick Switcher: the primary clipboard history picker interface.
///
/// Hosted in an NSPanel via FloatingPanelController.
/// Keyboard-first: type to search, arrows to navigate, Return to select,
/// Cmd+S to toggle saved, Escape to close.
///
/// Phase 8A: row click targets are split into two sibling buttons:
/// - The row body button performs the primary action (copy or direct paste).
/// - The star button only toggles saved state and never performs a primary
///   action, never closes the panel, never calls PasteboardWriter or
///   FloatingPanelController.hide().
///
/// This is the fix for the QA-reported bug where clicking the star in
/// Automatic Paste mode also triggered a paste into the previous app.
struct QuickSwitcherView: View {

    @ObservedObject var sessionStore: SessionHistoryStore
    let footerHint: String
    let modeLabel: String
    let isSavedHistoryAvailable: Bool
    let onPrimaryAction: (ClipboardEntry) -> Void
    let onDismiss: () -> Void
    let onToggleSave: (ClipboardEntry) -> String
    let onRemoveSaved: (ClipboardEntry) -> String
    let onDeleteFromSession: (ClipboardEntry) -> Void

    @State private var searchText = ""
    @State private var selection: UUID?
    @State private var feedbackMessage: String?
    @State private var feedbackTask: Task<Void, Never>?
    @FocusState private var searchFieldFocused: Bool
    /// Hover state for the "Search Saved History" escalation row (Phase 18C).
    /// Drives a subtle background fill so the row reads as interactive, like
    /// a Spotlight/Raycast result row, instead of flat static text.
    @State private var isHoveringSavedHistoryRow = false

    private var filteredEntries: [ClipboardEntry] {
        // Phase 18C: route through the session store's lazily-built inverted
        // index instead of a per-keystroke linear scan. Semantics are
        // identical to the old `searchService.search` path — the index
        // narrows to candidates, then the shared `SearchPredicate` confirms
        // each — so this is a pure performance change with no behavior drift.
        sessionStore.search(query: searchText)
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
                            // Autonomous UX fix #3: explicit hit target. The
                            // SF Symbol alone leaves a sub-16pt tappable area;
                            // give it a 20x20 box so it's reachable near the
                            // panel corner without precise aiming.
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
                // Panel close button. The borderless HUD conversion removed
                // the native title-bar close affordance, so the SwiftUI view
                // owns the dismissal surface. Uses the plain `xmark` glyph
                // (not xmark.circle.fill, which the clear-search button above
                // already uses) to keep the two affordances visually distinct.
                // Wired to `onDismiss`, which FloatingPanelController routes
                // to hidePanel() — the same path the Escape backstop uses, so
                // the close button and Escape are guaranteed to run identical
                // teardown (monitor removal + orderOut).
                Button(action: { onDismiss() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
                .accessibilityHint("Closes the Quick Switcher")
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
        // HUD chrome — the panel itself is now borderless + transparent, so
        // the SwiftUI view owns the visual window shape: material background,
        // rounded corners, and a hairline border for definition against any
        // wallpaper. clipShape ensures the inner List/Dividers round off at
        // the corners instead of poking past the rounded material.
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: FloatingPanelController.panelCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: FloatingPanelController.panelCornerRadius)
                .strokeBorder(.quaternary, lineWidth: FloatingPanelController.panelBorderWidth)
        )
        // Autonomous UX fix #1: kill the AppKit focus ring. `.focusable()`
        // is needed so `.onKeyPress` receives events when the search field
        // is not yet the first responder, but on macOS the focusable state
        // draws a blue focus ring around the entire HUD whenever the
        // container holds focus — glaring against a borderless overlay.
        // `.focusEffectDisabled()` keeps focusability while suppressing the
        // ring.
        .focusable()
        .focusEffectDisabled()
        .onAppear {
            searchFieldFocused = true
            if selection == nil {
                selection = filteredEntries.first?.id
            }
        }
        .onChange(of: searchText) { _, _ in
            selection = filteredEntries.first?.id
        }
        .onChange(of: sessionStore.entries) { _, _ in
            // If the selected entry was removed from the session store
            // (e.g., deleted by the user or evicted by dedup), reset to the
            // first available row so the highlight never desyncs.
            if let id = selection, !filteredEntries.contains(where: { $0.id == id }) {
                selection = filteredEntries.first?.id
            }
        }
        .onKeyPress(.escape) {
            onDismiss()
            return .handled
        }
        .onKeyPress(.return) {
            handleReturn()
            return .handled
        }
        .onKeyPress(keys: ["\r"]) { keyPress in
            // Phase 18C: Cmd+Return escalates the current query into Saved
            // History. Offered for *any* non-blank query regardless of whether
            // the session list is empty — the key UX win over the old
            // empty-state-only button. A plain Return activates the selected
            // row as before (handled by the `.onKeyPress(.return)` above).
            // Eligibility for the escalation is decided by the shared,
            // testable `SavedHistorySearchIntent.shouldOffer` helper so the
            // view and tests agree. The `keys:` + modifier-guard form mirrors
            // the existing Cmd+S handler's proven pattern (the
            // `.onKeyPress(_:modifiers:)` overload is not available on this
            // SDK, and `.onKeyPress(.return)` takes a zero-arg closure that
            // cannot inspect modifiers).
            guard keyPress.modifiers.contains(.command) else { return .ignored }
            escalateToSavedHistory()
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
        .onReceive(NotificationCenter.default.publisher(for: .quickSwitcherCmdSPressed)) { _ in
            toggleSaveSelected()
        }
        .onReceive(NotificationCenter.default.publisher(for: .quickSwitcherPanelDidOpen)) { _ in
            // Belt-and-suspenders alongside the fresh-view guarantee in
            // FloatingPanelController.resetView(). Ensures search text,
            // selection, and focus all snap back to a clean state on every
            // panel open, even if SwiftUI somehow preserves @State across a
            // hosting controller swap.
            searchText = ""
            selection = filteredEntries.first?.id
            searchFieldFocused = true
        }
    }

    // MARK: - Subviews

    private var listView: some View {
        ScrollViewReader { proxy in
            List(filteredEntries, selection: $selection) { entry in
                QuickSwitcherRow(
                    entry: entry,
                    isSelected: selection == entry.id,
                    savedAvailable: isSavedHistoryAvailable,
                    primaryActionLabel: modeLabel,
                    onPrimaryAction: { onPrimaryAction(entry) },
                    onToggleSave: { toggleSave(entry) },
                    onRemoveSaved: { removeSaved(entry) },
                    onDeleteFromSession: { deleteFromSession(entry) }
                )
                .tag(entry.id)
            }
            .listStyle(.plain)
            // Autonomous UX fix #2: hide the scrollbar. The List's native
            // scroller renders on top of the right-side star hit target on
            // every row — overlapping it precisely when the user is most
            // likely to click save. The panel is keyboard-first (arrow keys
            // + return), so the scrollbar is redundant; hiding it matches
            // Spotlight/Raycast and removes the overlap.
            .scrollIndicators(.hidden)
            .onChange(of: selection) { _, newValue in
                if let id = newValue {
                    withAnimation(.easeOut(duration: 0.1)) {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .quickSwitcherPanelDidOpen)) { _ in
                // Explicit scroll-to-top on panel open. The view is recreated
                // each time (guaranteeing fresh @State), but this ensures the
                // ScrollView also snaps to the first row even if SwiftUI
                // preserves internal scroll offset across hosting controller
                // swaps.
                if let firstID = filteredEntries.first?.id {
                    proxy.scrollTo(firstID, anchor: .top)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            EmptyStateView(content: currentEmptyState)
            // Phase 18C: the "Search Saved History" escalation is now a
            // visually distinct, hover-responsive, keyboard-reachable row
            // rather than flat static text. It posts a
            // `SavedHistorySearchIntent` (observed by
            // FloatingPanelController) which brings the Saved History window
            // front with the current query pre-seeded. Eligibility is shared
            // with the Cmd+Return handler via `shouldOffer` so the two paths
            // cannot disagree.
            if SavedHistorySearchIntent.shouldOffer(
                query: searchText,
                isSavedHistoryAvailable: isSavedHistoryAvailable
            ) {
                savedHistoryEscalationRow
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
    }

    /// The tappable row that escalates the current query into Saved History
    /// (Phase 18C). Visually distinct from flat text: leading tray icon,
    /// `.secondary` title, trailing chevron, and a `.quaternary` background
    /// fill on hover so it reads as interactive like a Spotlight/Raycast row.
    /// Keeps `.buttonStyle(.plain)` + `.contentShape(Rectangle())` for a full
    /// hit target, and retains the existing `.secondary` styling tone.
    private var savedHistoryEscalationRow: some View {
        Button(action: escalateToSavedHistory) {
            HStack(spacing: 8) {
                Image(systemName: "tray.full")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("Search Saved History\u{2026}")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHoveringSavedHistoryRow
                          ? Color.secondary.opacity(0.12)
                          : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHoveringSavedHistoryRow = hovering
        }
        .padding(.top, 4)
        .accessibilityLabel("Search Saved History")
        .accessibilityHint("Opens Saved History with the current search query")
    }

    /// Resolves the empty-state copy from the current search text via the
    /// shared, testable `EmptyStateContent` model.
    private var currentEmptyState: EmptyStateContent {
        EmptyStateContent.resolve(
            emptyState: .quickSwitcherEmptySession,
            noResultsState: EmptyStateContent.quickSwitcherNoSearchResults(query:),
            searchText: searchText
        )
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
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .animation(.easeInOut(duration: 0.2), value: feedbackMessage)
    }

    // MARK: - Keyboard Actions

    private func handleReturn() {
        if let selectedId = selection,
           let entry = filteredEntries.first(where: { $0.id == selectedId }) {
            onPrimaryAction(entry)
        } else if let first = filteredEntries.first {
            onPrimaryAction(first)
        }
    }

    /// Escalate the current query into Saved History (Phase 18C). Posts a
    /// `SavedHistorySearchIntent` carrying the trimmed query; the panel
    /// controller observes it, hides the Quick Switcher, and brings Saved
    /// History to the front with the query pre-seeded. No-op when the
    /// escalation is not eligible (guarded by the shared `shouldOffer`
    /// rule), which keeps the Cmd+Return path honest even if the key event
    /// somehow fires with a blank query or an unavailable store.
    private func escalateToSavedHistory() {
        guard SavedHistorySearchIntent.shouldOffer(
            query: searchText,
            isSavedHistoryAvailable: isSavedHistoryAvailable
        ) else { return }
        SavedHistorySearchIntent(query: searchText).post()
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

        // Re-assert search-field focus after every keyboard navigation.
        // Prevents silent focus loss when the user mashes arrow keys after
        // clicking a row (the Button briefly steals first responder).
        searchFieldFocused = true
    }

    // MARK: - Save Toggle

    private func toggleSaveSelected() {
        guard let selectedId = selection,
              let entry = filteredEntries.first(where: { $0.id == selectedId }) else {
            return
        }
        toggleSave(entry)
        searchFieldFocused = true
    }

    private func toggleSave(_ entry: ClipboardEntry) {
        let message = onToggleSave(entry)
        showFeedback(message)
    }

    private func removeSaved(_ entry: ClipboardEntry) {
        let message = onRemoveSaved(entry)
        showFeedback(message)
    }

    private func deleteFromSession(_ entry: ClipboardEntry) {
        onDeleteFromSession(entry)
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

// MARK: - Row

/// One row in the Quick Switcher list.
///
/// Phase 8A: the row body and the star are **sibling** buttons, not
/// nested. The row body is a Button that performs the primary action
/// (copy or paste depending on mode). The star is a separate Button
/// that only toggles saved state. This is the fix for the
/// "star click also pastes" bug.
///
/// The star uses `.buttonStyle(.plain)` and an explicit 32x32 frame
/// for a clear, native-feeling hit target. The row body button uses
/// `.buttonStyle(.plain)` and `.contentShape(Rectangle())` so the
/// entire content area (except the star's hit area) is clickable for
/// the primary action.
private struct QuickSwitcherRow: View {

    let entry: ClipboardEntry
    let isSelected: Bool
    let savedAvailable: Bool
    let primaryActionLabel: String
    let onPrimaryAction: () -> Void
    let onToggleSave: () -> Void
    let onRemoveSaved: () -> Void
    let onDeleteFromSession: () -> Void

    private var isSaved: Bool { entry.savedEntryID != nil }

    /// Star color: yellow when saved, secondary grey when available,
    /// tertiary (dimmed) when the saved store is unavailable so the
    /// affordance stays visible without implying it is interactive.
    private var starColor: Color {
        guard savedAvailable else { return Color.secondary.opacity(0.35) }
        return isSaved ? .yellow : .secondary
    }

    var body: some View {
        HStack(spacing: 8) {
            // Primary action target — sibling to the star, not a parent.
            // The List still owns the row selection (set externally).
            Button(action: onPrimaryAction) {
                rowContent
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
            .accessibilityLabel("\(primaryActionLabel) clipboard item")
            .accessibilityHint(primaryActionHint)
            .contextMenu { contextMenuItems }

            // Save toggle — always rendered as a sibling button with an
            // independent 32x32 hit area (Phase 8A architecture). When the
            // saved store is unavailable the button is disabled and dimmed
            // so the star stays visible without performing a no-op action.
            Button(action: onToggleSave) {
                Image(systemName: isSaved ? "star.fill" : "star")
                    .font(.system(size: 14))
                    .foregroundStyle(starColor)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!savedAvailable)
            .help(savedAvailable
                ? (isSaved ? "Remove from Saved History" : "Save to Saved History")
                : "Saved History is unavailable")
            .accessibilityLabel(isSaved ? "Remove from Saved History" : "Save item")
            .accessibilityHint(savedAvailable
                ? (isSaved
                    ? "Removes this item from Saved History without pasting it"
                    : "Saves this clipboard item to Saved History without pasting it")
                : "Saved History is currently unavailable")
            .contextMenu {
                if savedAvailable {
                    starContextMenuItems
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var rowContent: some View {
        HStack(alignment: .top, spacing: 8) {
            // Phase 13-14: show thumbnail for image/PDF entries, SF Symbol for others
            if (entry.preview.iconName == "photo" || entry.items.first?.preferredKind == .pdf),
               let imageData = extractThumbnailData(from: entry) {
                SwiftUI.Image(nsImage: NSImage(data: imageData) ?? NSImage())
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
                    .padding(.top, 2)
            } else {
                Image(systemName: entry.preview.iconName)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .padding(.top, 2)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.preview.title)
                    .font(.body)
                    .lineLimit(2)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 6) {
                    if let subtitle = entry.preview.subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if entry.preview.subtitle != nil && entry.source.displayName != nil {
                        Text("\u{00B7}")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    if let appName = entry.source.displayName, appName != entry.preview.subtitle {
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
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// Extract thumbnail PNG data from an image or PDF entry's payload.
    private func extractThumbnailData(from entry: ClipboardEntry) -> Data? {
        guard let primaryItem = entry.items.first else { return nil }
        let kind = primaryItem.preferredKind
        guard kind == .image || kind == .pdf else { return nil }
        for rep in primaryItem.representations {
            if case .data(let d) = rep.storage {
                // Try image payload
                if kind == .image,
                   let payload = try? JSONDecoder().decode(ImageClipboardPayload.self, from: d) {
                    return payload.thumbnailPNGData
                }
                // Try PDF payload
                if kind == .pdf,
                   let payload = try? JSONDecoder().decode(PDFClipboardPayload.self, from: d) {
                    return payload.thumbnailPNGData
                }
            }
        }
        return nil
    }

    private var primaryActionHint: String {
        primaryActionLabel.lowercased().contains("paste")
            ? "Pastes this item into the previously active app if possible"
            : "Copies this item to the clipboard"
    }

    // MARK: - Context menu (row body)

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(primaryActionLabel) {
            onPrimaryAction()
        }
        if savedAvailable {
            Divider()
            if isSaved {
                Button("Remove from Saved History") {
                    onRemoveSaved()
                }
            } else {
                Button("Save to Saved History") {
                    onToggleSave()
                }
            }
        }
        Divider()
        Button("Delete from Current Session", role: .destructive) {
            onDeleteFromSession()
        }
    }

    // MARK: - Context menu (star)

    @ViewBuilder
    private var starContextMenuItems: some View {
        if isSaved {
            Button("Remove from Saved History") {
                onRemoveSaved()
            }
        } else {
            Button("Save to Saved History") {
                onToggleSave()
            }
        }
    }
}
