# Testing

## Automated Tests

Run unit tests:
```bash
swift test
```

Current test coverage:
- `DeduplicationEngineTests` — duplicate detection against most recent entry
- `SearchServiceTests` — case-insensitive filtering, partial match, empty results
- `ClipboardPreviewTests` — truncation, whitespace handling, empty placeholder
- `SessionHistoryStoreTests` — add/clear/limit/remove behavior

## Manual Test Matrix

### Phase 0: Project Skeleton
- [ ] App builds: `./Scripts/build-app.sh`
- [ ] App launches: `open .build/ClipboardManagerAllInOne.app`
- [ ] No Dock icon appears (LSUIElement = true)
- [ ] No window appears

### Phase 1: Menu Bar App
- [ ] Clipboard icon appears in menu bar
- [ ] Click icon → menu opens
- [ ] "Open Clipboard History" item visible with Cmd+Shift+V shortcut
- [ ] "Pause Capture" / "Resume Capture" toggle works
- [ ] "Session: 0 items" shown
- [ ] "Clear Current Session…" visible
- [ ] "Preferences…" is disabled
- [ ] "Quit" works (Cmd+Q from menu)

### Phase 2: Clipboard Monitor
- [ ] Copy text in TextEdit → check console for "[ClipboardMonitor] Captured:"
- [ ] Copy same text twice → second is skipped (dedup)
- [ ] Pause capture → copy text → nothing captured
- [ ] Resume capture → copy text → captured
- [ ] No session data written to disk (check ~/Library/Caches/com.local.clipboard-manager-all-in-one/SessionBlobs/ — should be empty)

### Phase 3: Session History
- [ ] Copy 3 different texts → menu shows "Session: 3 items"
- [ ] "Clear Current Session…" → confirmation alert appears with count
- [ ] Confirm clear → count returns to 0
- [ ] Quit and relaunch → session is empty

### Phase 4: Quick Switcher
- [ ] Press Cmd+Shift+V → switcher appears near cursor
- [ ] Switcher shows 420×480 panel
- [ ] Copied text history listed (newest first)
- [ ] Type in search → entries filtered
- [ ] Up/Down arrows move selection
- [ ] Escape closes panel
- [ ] Menu "Open Clipboard History" opens same panel
- [ ] Source app name shown for each entry
- [ ] Relative timestamp shown for each entry
- [ ] Footer shows item count

### Phase 4.5: Copy-Back
- [ ] Copy text A in TextEdit
- [ ] Copy text B in TextEdit
- [ ] Open switcher (Cmd+Shift+V)
- [ ] Select text A (double-click or select + Return)
- [ ] Switch to TextEdit, press Cmd+V → text A pastes
- [ ] Open switcher again → no duplicate capture of the copy-back write
