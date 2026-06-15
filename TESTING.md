# Testing

## Automated Tests

Run unit tests:
```bash
swift test
```

Current test suites (40 tests):
- `DeduplicationEngineTests` — duplicate detection via content hash
- `SearchServiceTests` — filtering, case-insensitivity, empty/whitespace/newline queries
- `ClipboardPreviewTests` — truncation, whitespace, multiline, empty placeholder
- `SessionHistoryStoreTests` — add/clear/remove/limit boundary at 100 and 101
- `PasteboardAccessControllerTests` — safe reads, changeCount, empty pasteboard
- `ClipboardMonitorTests` — self-write suppression arming

### Behaviors requiring manual QA (hard to unit test)

- Full capture pipeline (ClipboardMonitor polling + AppKit pasteboard access)
- Panel positioning near cursor and screen-edge clamping
- Keyboard navigation in the Quick Switcher (requires SwiftUI/AppKit runtime)
- Self-write suppression during live copy-back (timing-dependent)
- Menu bar item visibility and shortcut status display
- Panel confirmation view rendering after copy-back

---

## Manual QA Checklist

Build the app first:
```bash
./Scripts/build-app.sh
open .build/ClipboardManagerAllInOne.app
```

### Basic Launch

- [ ] App launches with no Dock icon (LSUIElement = true)
- [ ] Menu bar icon (clipboard/list.clipboard SF Symbol) appears in the menu bar
- [ ] Clicking the menu bar icon opens the menu
- [ ] "Open Clipboard History" item is visible
- [ ] "Pause Capture" / "Resume Capture" toggle is visible
- [ ] "Session: 0 items" is shown
- [ ] "Clear Current Session..." is visible
- [ ] "Quit Clipboard Manager All In One" works (Cmd+Q from menu)
- [ ] Quit and relaunch — session is empty (no persistence)

### Clipboard Capture

- [ ] Copy text from TextEdit — item appears in switcher (check console for `[ClipboardMonitor] Captured:`)
- [ ] Copy text from Safari — item appears
- [ ] Copy text from Terminal — item appears
- [ ] Copy the same text twice — second copy is NOT added (deduplication)
- [ ] Pause capture from the menu — copy text — nothing is captured
- [ ] Resume capture — copy text — item IS captured
- [ ] Copy from a password manager (if available) — concealed content is skipped
- [ ] Session count in the menu updates after each capture

### Quick Switcher

- [ ] Cmd+Shift+V opens the panel
- [ ] "Open Clipboard History" menu item also opens the panel
- [ ] Panel appears near the cursor position
- [ ] Panel is clamped to visible screen bounds (move cursor to screen edge and open)
- [ ] Copied items listed newest-first with source app name and relative timestamp
- [ ] Typing in the search field filters results
- [ ] Up/Down arrow keys move the selection
- [ ] Return copies the selected item back to clipboard
- [ ] Single-click on a row copies that item and closes the panel
- [ ] Escape closes the panel
- [ ] Footer shows item count and "Click or Return to copy" hint
- [ ] Behavior in a fullscreen app (panel should appear over the fullscreen window)
- [ ] Behavior on a secondary display (if available) — panel appears on the screen containing the cursor

### Copy-Back

- [ ] Copy text A in TextEdit
- [ ] Copy text B in TextEdit
- [ ] Open switcher (Cmd+Shift+V)
- [ ] Select text A (single-click or arrow + Return)
- [ ] Confirmation "Copied — press Cmd+V to paste" appears briefly
- [ ] Panel closes after ~1 second
- [ ] Switch to TextEdit, press Cmd+V — text A pastes
- [ ] Open switcher again — no duplicate capture of the copy-back write
- [ ] Console shows `[CopyBack] Copied: <text> — press Cmd+V to paste`

### Shortcut Status

- [ ] If Cmd+Shift+V is available, no "Shortcut unavailable" item appears in the menu
- [ ] If another app owns Cmd+Shift+V, "Shortcut unavailable" appears as a disabled menu item
- [ ] "Open Clipboard History" menu item still works regardless of shortcut status

### Session Management

- [ ] Copy 3 different texts — menu shows "Session: 3 items"
- [ ] "Clear Current Session..." — confirmation alert with correct count
- [ ] Confirm clear — count returns to 0
- [ ] Quit and relaunch — session is empty

### Disk Hygiene

- [ ] No session data in ~/Library/Caches/com.local.clipboard-manager-all-in-one/SessionBlobs/ (should be empty)
- [ ] No session data in ~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/ (should be empty)

---

## Known Limitations

- **Direct auto-paste is not implemented.** The app copies the selected item to the clipboard; the user must press Cmd+V manually.
- **Saved history is not implemented.** Session history is in-memory only and is cleared on quit.
- **Only plain text is supported.** Images, PDFs, files, rich text, and URLs are not captured.
- **Outside-click dismissal is limited.** The panel does not dismiss when clicking outside it (no global mouse monitor). Use Escape or select an item to close.
- **macOS pasteboard permission behavior** on macOS 15.4+ still needs explicit testing. The system may show a pasteboard access banner when the app reads clipboard contents.
