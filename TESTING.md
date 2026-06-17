# Testing

## External Alpha Test Plan

Phase 17 introduces a structured external alpha test plan for real-world tester use.

- **Test Plan:** [QA/External-Alpha-Test-Plan.md](QA/External-Alpha-Test-Plan.md)
- **Bug Report Template:** [QA/External-Alpha-Bug-Report-Template.md](QA/External-Alpha-Bug-Report-Template.md)
- **Triage Rules:** [QA/External-Alpha-Triage-Rules.md](QA/External-Alpha-Triage-Rules.md)
- **Feedback Log:** [QA/External-Alpha-Feedback-Log.md](QA/External-Alpha-Feedback-Log.md)
- **Summary:** [QA/External-Alpha-Summary.md](QA/External-Alpha-Summary.md)

### Triage Workflow

When external feedback arrives:
1. Enter into `QA/External-Alpha-Feedback-Log.md` with unique ID and status `new`.
2. Classify severity per `QA/External-Alpha-Triage-Rules.md`:
   - **P0:** App cannot launch, crashes repeatedly, data loss, storage corruption, capture completely broken, system hang.
   - **P1:** Automatic Paste unrecoverable, shortcut broken, saved history broken, blobs missing, exclusion fails, privacy violated, install flow broken.
   - **P2 (defer):** Paste fidelity, visual polish, minor copy, unsupported format requests, thumbnail quality.
   - **P3 (defer):** Feature requests (HEIC/GIF/BMP, OCR, cloud sync, auto-update, tags, etc.).
3. Attempt to reproduce.
4. P0/P1: fix, add regression test, update status to `fixed`.
5. P2/P3: document in log, status to `deferred`.
6. Cannot reproduce: status to `cannot reproduce`, ask tester for more info.
7. By design: status to `by design`, explain to tester.

### Release-Blocker Policy

- **Only P0 and P1 bugs are fixed during Phase 17.**
- P2 and P3 issues are documented and deferred to future phases.
- No new features, capture types, or product surface are added.
- All fixes include regression tests where practical.
- After each fix: re-run `swift test`, build, and release verification.

---

## Automated Tests

Run unit tests:
```bash
swift test
```

Current test suites (802+ tests):
- `DeduplicationEngineTests` — duplicate detection via content hash
- `SearchServiceTests` — filtering, case-insensitivity, empty/whitespace/newline queries
- `ClipboardPreviewTests` — truncation, whitespace, multiline, empty placeholder
- `SessionHistoryStoreTests` — add/clear/remove/limit boundary, saved-state marking, eviction of saved rows, reconciliation (orphan clearing, valid marker preservation)
- `PasteboardAccessControllerTests` — safe reads, changeCount, empty pasteboard
- `PasteControllerTests` — copy-only writes, direct paste fallbacks, self-write suppression
- `PasteModeTests` — default is copyOnly, persistence, unknown value fallback
- `ChangeCountSuppressionTests` — suppression arming and release
- `ClipboardMonitorTests` — self-write suppression behavior
- `SavedHistoryStoreTests` — save/fetch/delete/clearAll/search/duplicate-hash, savedEntry(forID:), in-memory SwiftData
- `PrivacyReminderManagerTests` — onboarding defaults, acknowledgement persistence, reset, transition
- `ExcludedAppsTests` — add/remove/clear, duplicate prevention, nil safety, persistence
- `CapturePolicyTests` — excluded source skipped, non-excluded captured, nil/empty bundle ID never excluded
- `StorageInspectorTests` — byte formatting (B/KB/MB/GB), missing store reports size 0, directory size, non-existent paths
- `ClearAllDataTests` — excluded apps cleared, onboarding reset, paste mode reset to copyOnly, saved history cleared, session cleared, persistence across instances
- `StorageWarningTests` — threshold default (1000), below/at/above threshold behavior, custom threshold, zero fallback, persistence
- `QuickSwitcherRowActionTests` — action enum feedback messages, footer hint per mode + AX state, primary action label per mode + AX state, session-delete isolation
- `AccessibilityPermissionStatusTests` (Phase 8B) — diagnostic snapshot fields, `tccutil` reset command, fallback message wording, signing-class labels
- `ShortcutCustomizationTests` (Phase 8C) — ShortcutDefinition model, Codable round-trip, modifier detection, display formatter with macOS-conventional modifier ordering, validator (valid/warning/invalid cases), SettingsManager shortcut persistence, corrupted data fallback, Clear All Data reset
- `URLAndFileReferenceTests` (Phase 9) — URL detection, file reference capture, multi-file support
- `Phase9ATests` (Phase 9A) — capture priority, URL detection polish, preview formatting, diagnostics
- `Phase10Tests` (Phase 10) — RTF/HTML capture, formatted text extraction, capture priority with formatted entries
- `Phase10ATests` (Phase 10A) — RTF/HTML hardening, browser URL heuristic, diagnostics extension
- `Phase13Tests` (Phase 13) — Image detection/planner, image normalization, BlobStorageManager, image saved history, pasteboard writer images, thumbnail generation, size caps

- `Phase15Tests` (52 tests) — StorageInspector breakdown snapshots, BlobIntegrityAuditor audit and cleanup, isUnsafePath checks, orphan blob deletion, storage warning levels, PreferencesVM dashboard state, save/delete/clear regression for all 7 capture types

---

## Phase 16 Alpha Polish Checklist

> **Phase 16** is an alpha polish phase. No new capture types or features.

### Onboarding Readability
- [ ] First-launch onboarding text is concise and organized into sections (Privacy / Capture / Paste)
- [ ] Privacy commitment is clear: local-only, memory-only session, explicit-save only
- [ ] Supported capture types listed without overwhelming detail
- [ ] "No networking, analytics, or telemetry" prominently stated
- [ ] Onboarding can be re-opened from menu bar (Privacy Notice…)

### Menu Clarity
- [ ] Menu groups are clearly separated by dividers
- [ ] "Current Session: N items" instead of "Session: N items"
- [ ] Storage status line visible ("Storage: X MB")
- [ ] "Storage Diagnostics…" menu item available
- [ ] "Quit Clipboard Manager" (not verbose "Quit Clipboard Manager All In One")
- [ ] Accessibility status only shown when relevant (Automatic Paste mode)
- [ ] Destructive actions (Clear Session, Clear Saved, Clear All Data) grouped together

### Quick Switcher Empty/No-Results
- [ ] Empty state: "Nothing copied yet. Start copying and your history will appear here."
- [ ] Search no-results: "No session results for '[query]'." with "Search Saved History…" button
- [ ] Footer hints clear: copy/paste actions, star to save, ⌘S shortcut
- [ ] Save/unsave feedback appears briefly in footer

### Saved History Empty/No-Results
- [ ] Empty state: "No saved items yet. Save items from the Clipboard History with the star button or ⌘S."
- [ ] Search no-results: "No saved results for '[query]'. Try a different search or clear the field."
- [ ] Missing blob rows show orange warning icon and "Missing file" label
- [ ] Copy/Paste disabled for missing blob entries

### Preferences Clarity
- [ ] No duplicate buttons (Open Saved History, Open Privacy Notice, Clear All Data each appear once)
- [ ] Section ordering: General, Capture, Paste, Saved History, Storage, Privacy
- [ ] Shortcut note suggests ⌘⌥V as alternative to ⌘⇧V
- [ ] Storage dashboard shows counts by kind, size breakdown, warnings
- [ ] Warnings use consistent terminology

### Storage Dashboard Clarity
- [ ] Counts broken down: Text/URL/RTF/HTML, Images, PDFs
- [ ] Size breakdown: metadata store, image blobs, PDF blobs, thumbnails
- [ ] Warning messages consistent (threshold, orphans, missing)
- [ ] Diagnostic report copyable with privacy notes

### Destructive Action Confirmation
- [ ] Clear Current Session: confirms count, "This cannot be undone"
- [ ] Clear Saved History: confirms count, "This cannot be undone"
- [ ] Clear All Data: lists all affected data, "This cannot be undone"
- [ ] Clean Up Orphan Blobs: shows orphan count and size, "permanently deleted"

### Copy/Paste Feedback
- [ ] Copy Only: "Copied — press ⌘V to paste"
- [ ] Automatic Paste + Accessibility: no confirmation, direct paste
- [ ] Automatic Paste fallback: "Copied — Automatic Paste needs Accessibility permission"
- [ ] Ad-hoc build fallback: "Copied — Accessibility permission may need to be re-granted"

### Shortcut Customization Messaging
- [ ] Invalid shortcut: red error with reason
- [ ] Warning shortcut: orange warning, still accepted
- [ ] Valid shortcut: no message
- [ ] Inline note: "Default: ⌘⇧V. If this conflicts with Paste and Match Style, try ⌘⌥V instead."

### Accessibility Flow Messaging
- [ ] Live status in Preferences: "Automatic Paste is available" or "needs Accessibility permission"
- [ ] Diagnostic block: mode, trust, bundle ID, app path, signing class
- [ ] Troubleshooting command copyable
- [ ] Menu bar status line updates live

### Tester Packet Review
- [ ] Release/Alpha-0.4.0-Tester-Packet.md exists
- [ ] Install instructions clear
- [ ] Permission instructions clear
- [ ] Core workflows documented
- [ ] Known limitations listed
- [ ] Bug report template included
- [ ] Uninstall/reset instructions included

### Regression (Phase 16)
- [ ] Plain text capture unchanged
- [ ] URL capture unchanged
- [ ] File reference capture unchanged
- [ ] Rich text/HTML capture unchanged
- [ ] Image capture unchanged
- [ ] PDF capture unchanged
- [ ] Shortcut customization persists
- [ ] Star click save still works
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Clear Saved History works
- [ ] Clear All Data resets everything
- [ ] 802 tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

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

### Paste Mode Menu

- [ ] Menu shows "Paste Mode: Copy Only" by default
- [ ] Clicking it changes to "Paste Mode: Automatic Paste"
- [ ] Clicking again changes back to "Paste Mode: Copy Only"
- [ ] Switching to Automatic Paste triggers the system Accessibility prompt (first time only)
- [ ] "Enable Automatic Paste..." item appears when mode is Automatic Paste and AX is not granted
- [ ] Clicking "Enable Automatic Paste..." opens System Settings > Privacy & Security > Accessibility
- [ ] After granting AX and relaunching, "Enable Automatic Paste..." is hidden
- [ ] Paste mode persists across quit/relaunch

### Copy-Only Mode

- [ ] Set Paste Mode to Copy Only
- [ ] Copy text A in TextEdit
- [ ] Copy text B in TextEdit
- [ ] Open switcher (Cmd+Shift+V)
- [ ] Select A
- [ ] Confirmation says "Copied — press Cmd+V to paste"
- [ ] Panel closes after ~0.9s
- [ ] Press Cmd+V in TextEdit — text A pastes
- [ ] No CGEvent is posted (check console — no "Cmd+V posted" message)

### Automatic Paste Without Accessibility

- [ ] Set Paste Mode to Automatic Paste
- [ ] Do NOT grant Accessibility permission
- [ ] Select an item from the switcher
- [ ] Confirmation says "Automatic paste needs Accessibility permission. Item copied instead."
- [ ] No CGEvent paste is attempted (check console)
- [ ] Item is on the clipboard — manual Cmd+V works

### Automatic Paste With Accessibility

- [ ] Grant Accessibility permission to the app in System Settings
- [ ] Quit and relaunch the app if macOS requires it
- [ ] Set Paste Mode to Automatic Paste
- [ ] Copy text A in TextEdit
- [ ] Copy text B in TextEdit
- [ ] In TextEdit, press Cmd+Shift+V, select A
- [ ] Panel hides immediately (no 0.9s confirmation)
- [ ] Text A pastes directly into TextEdit
- [ ] Repeat in a Safari text field
- [ ] Repeat in Notes
- [ ] Repeat in Terminal
- [ ] Repeat from fullscreen Safari/TextEdit if possible
- [ ] Repeat on secondary display if available
- [ ] Console shows "[PasteController] Cmd+V posted: true"

### Failure Cases

- [ ] Open switcher from the menu bar (not the hotkey)
- [ ] Select an item
- [ ] Fallback to copy-only (previousApp is nil when opened from menu)
- [ ] Confirmation says "Copied — press Cmd+V to paste"
- [ ] Quit the target app (e.g. TextEdit) before selecting an item
- [ ] Open switcher via hotkey from another app
- [ ] Select an item — falls back to copy-only (previousApp terminated)
- [ ] No duplicate capture appears from the app's own pasteboard write

---

## Known Limitations

- **Some apps may refuse synthetic paste.** Certain sandboxed apps, password fields, or security-focused input fields may ignore synthetic Cmd+V events. In those cases, the item is still on the clipboard — press Cmd+V manually.
- **Menu-opened switcher cannot direct-paste.** When the Quick Switcher is opened from the menu bar (not the global hotkey), there is no reliable previous app to reactivate, so paste-back always falls back to copy-only.
- **Activation timing is best-effort.** The app polls for up to 300ms waiting for the previous app to become frontmost. If activation is slow (rare), the item remains on the clipboard.
- **Only plain text, URLs, and file references are supported.** Images, PDFs, rich text, file contents, and webpage metadata are not captured. File references store paths/URLs only — no file contents are read.
- **Outside-click dismissal is limited.** The panel does not dismiss when clicking outside it (no global mouse monitor). Use Escape or select an item to close.
- **macOS pasteboard permission behavior** on macOS 15.4+ still needs explicit testing. The system may show a pasteboard access banner when the app reads clipboard contents.

---

## Phase 5.5 Manual QA

### Onboarding (Fresh Install)

**Preparation:** Reset app defaults to simulate a fresh install:
```bash
defaults delete com.nousresearch.ClipboardManagerAllInOne 2>/dev/null
```

- [ ] Launch app
- [ ] Menu bar icon appears
- [ ] Onboarding window appears (centered, modest, not fullscreen)
- [ ] Menu shows "Complete Setup..." while onboarding is pending
- [ ] Copy text in another app before acknowledging
- [ ] Confirm the text is NOT captured (session count stays at 0)
- [ ] Onboarding window title: "Your clipboard, finally remembered"
- [ ] Privacy text mentions: local-only, no server, no analytics, pause/exclude/clear
- [ ] Click "Quit" — app quits
- [ ] Relaunch app — onboarding appears again
- [ ] Click "I understand — start capturing"
- [ ] Copy text in TextEdit
- [ ] Confirm it IS captured (session count increments)
- [ ] Quit and relaunch
- [ ] Confirm onboarding does NOT reappear
- [ ] Confirm capture starts normally on relaunch

### Privacy Notice (Re-open)

- [ ] Open the menu bar item
- [ ] Click "Privacy Notice..."
- [ ] Confirm the privacy notice window appears with the same content
- [ ] Close it
- [ ] Capture is still running (not interrupted by opening/closing the notice)

### App Exclusions

- [ ] Open Safari
- [ ] Copy text in Safari
- [ ] Confirm it IS captured
- [ ] Switch back to Safari (make it frontmost)
- [ ] Open menu bar item — "Exclude Safari from Capture" appears
- [ ] Click "Exclude Safari from Capture"
- [ ] Copy different text in Safari
- [ ] Confirm it is NOT captured (check session count and items)
- [ ] Copy text in TextEdit
- [ ] Confirm it IS captured
- [ ] Open menu bar — now shows "Allow Safari Capture" (toggle)
- [ ] Open "Manage Excluded Apps..."
- [ ] Confirm Safari is listed
- [ ] Click Remove on the Safari row
- [ ] Copy text in Safari
- [ ] Confirm it IS captured again
- [ ] Exclude multiple apps, then click "Clear All"
- [ ] Confirm all exclusions are removed
- [ ] "Exclude <App> from Capture" is disabled when no external app is known

### Automatic Paste Regression

- [ ] Copy Only mode: selecting an item still writes to clipboard, no CGEvent posted
- [ ] Automatic Paste without Accessibility: falls back to copy-only, item is on clipboard
- [ ] Automatic Paste with Accessibility: Cmd+V posts directly into previous app
- [ ] Menu-opened switcher (no previous app): falls back to copy-only

### Startup Persistence

- [ ] Quit the app
- [ ] Relaunch
- [ ] Session is empty (memory-only, cleared on quit)
- [ ] Onboarding state persists (does not reappear)
- [ ] Excluded apps persist across relaunch
- [ ] Paste mode persists across relaunch

## Phase 6 Manual QA

### Saved History Basic

- [ ] Copy text A
- [ ] Open Quick Switcher (Cmd+Shift+V)
- [ ] Save A with star icon or Cmd+S
- [ ] Confirm "Saved" feedback appears briefly
- [ ] Confirm star icon fills (yellow)
- [ ] Confirm saved count in menu bar increments
- [ ] Quit and relaunch the app
- [ ] Confirm current session is empty
- [ ] Open Saved History from menu
- [ ] Confirm A is still present in the list

### Save / Unsave Toggle

- [ ] Copy text, open Quick Switcher
- [ ] Save with Cmd+S — confirm "Saved" feedback
- [ ] Press Cmd+S again — confirm "Removed from Saved" feedback
- [ ] Confirm star icon toggles empty/filled
- [ ] Click star icon with mouse — toggles without closing panel or pasting
- [ ] Click row body — performs copy/paste as before (star state unchanged)

### Duplicate Save

- [ ] Copy the same text twice (deduplicated in session)
- [ ] Save the item
- [ ] Confirm only one saved record exists in Saved History window
- [ ] Unsave and re-save — still only one record

### Delete Saved Item

- [ ] Open Saved History window
- [ ] Delete one saved item (trash button)
- [ ] Confirm it disappears from the list
- [ ] Confirm saved count decrements
- [ ] Confirm matching session row's star clears (if still in session)

### Clear Saved History

- [ ] Save multiple items
- [ ] Use "Clear Saved History..." from menu or Saved History window
- [ ] Confirm confirmation alert appears with correct count
- [ ] Cancel — confirm records are NOT deleted
- [ ] Trigger again, confirm "Delete All"
- [ ] Confirm all saved records are deleted
- [ ] Confirm saved count is 0

### Saved History Search

- [ ] Save several items with different text
- [ ] Search in Saved History window
- [ ] Confirm results filter by text content (case-insensitive)
- [ ] Confirm results filter by source app name if available
- [ ] Clear search — confirm all saved items are shown (newest first)

### Saved History Copy / Paste

- [ ] Open Saved History
- [ ] Click Copy on a saved item
- [ ] Confirm text is on clipboard (paste elsewhere with Cmd+V)
- [ ] If Automatic Paste is enabled and Accessibility is trusted:
  - [ ] Click Paste — confirm it switches to previous app and pastes
- [ ] If Copy Only: Paste button is not shown

### Privacy — Memory vs Disk

- [ ] Copy text WITHOUT saving
- [ ] Quit and relaunch
- [ ] Confirm text is gone (session is memory-only)
- [ ] Save text explicitly
- [ ] Quit and relaunch
- [ ] Confirm saved text remains in Saved History

### Quick Switcher Saved Affordance

- [ ] Open Quick Switcher and search for text that has no session results
- [ ] Confirm "Search Saved History..." link appears (if SwiftData available)
- [ ] Click it — confirm Saved History window opens with query pre-filled

### SwiftData Unavailable Fallback

- [ ] (If testable) Remove store file permissions or simulate failure
- [ ] Confirm menu shows "Saved History Unavailable"
- [ ] Confirm saved history items are disabled
- [ ] Confirm clipboard picker still works as memory-only

### Regression

- [ ] Onboarding still gates capture on fresh defaults
- [ ] App exclusions still skip before content read
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Quick Switcher still opens with Cmd+Shift+V
- [ ] Session remains capped at 100

## Phase 6.5 Manual QA

### Storage Status

- [ ] Copy text, save it from the Quick Switcher
- [ ] Open Saved History window
- [ ] Confirm footer shows "1 saved items - X KB on disk" (or similar)
- [ ] Save a second item
- [ ] Confirm count and disk size update in the footer
- [ ] Delete one saved item
- [ ] Confirm count and disk size update
- [ ] Clear Saved History
- [ ] Confirm footer shows "0 saved items - 0 B on disk"

### Clear All Data

- [ ] Acknowledge onboarding
- [ ] Add an excluded app (e.g. exclude Safari)
- [ ] Save an item to saved history
- [ ] Enable Automatic Paste mode
- [ ] Pause capture
- [ ] Use "Clear All Data..." from the menu bar
- [ ] Confirm strong confirmation alert appears:
      - Title: "Clear all clipboard manager data?"
      - Body mentions: session, saved history, onboarding, exclusions, paste mode, cannot be undone
      - Buttons: "Clear All Data" and "Cancel"
- [ ] Click Cancel — nothing changes
- [ ] Trigger Clear All Data again, click "Clear All Data"
- [ ] Confirm saved history is empty
- [ ] Confirm current session is empty
- [ ] Confirm exclusions are cleared (Safari no longer excluded)
- [ ] Confirm paste mode is reset to Copy Only
- [ ] Confirm capture is NOT running (paused state reset but onboarding required)
- [ ] Confirm "Complete Setup..." appears in the menu bar
- [ ] Copy text in another app — confirm it is NOT captured
- [ ] Click "Complete Setup..." and acknowledge onboarding
- [ ] Copy text — confirm it IS captured now

### SwiftData Unavailable (Manual/Edge-Case)

This is hard to simulate reliably. Options:
- Make the Application Support directory read-only (chmod 000 on the store path)
- Fill the disk to near-zero space
- If the store was previously unavailable, confirm:
  - [ ] Menu shows "Saved History Unavailable"
  - [ ] Open Saved History shows the unavailable state
  - [ ] Saving from Quick Switcher shows "Could not save item" (non-crashing)
  - [ ] Clipboard capture and Quick Switcher still work normally

Note: This is listed as a manual/edge-case TODO because reliably corrupting the SwiftData store at runtime is not practical in automated tests.

### Storage Warning Threshold

- [ ] The warning threshold defaults to 1000 items (unit-tested)
- [ ] If saved history exceeds 1000 items (hard to reach manually):
      - Footer shows "Saved history is getting large. Review or clear old items."
      - No blocking alert interrupts the user
      - No automatic pruning occurs
- [ ] Below 1000 items, no warning text appears

### Session-Saved State Reconciliation

- [ ] Save an item from the Quick Switcher
- [ ] Delete it from the Saved History window
- [ ] Open Quick Switcher again — confirm the star icon is no longer filled (orphaned marker cleared)
- [ ] Save an item, quit the app, relaunch
- [ ] Open Saved History — confirm item persists
- [ ] Open Quick Switcher — confirm session is empty (memory-only)

### Regression (Phase 6.5)

- [ ] Copy/capture still works after onboarding
- [ ] App exclusions still skip before reading
- [ ] Quick Switcher still opens
- [ ] Save/unsave still works from Quick Switcher
- [ ] Saved history survives relaunch
- [ ] Copy-only still works (no CGEvent posted)
- [ ] Automatic Paste still falls back when AX missing
- [ ] Automatic Paste still works when AX granted

## Phase 7 Manual QA

### Preferences Window

- [ ] Open the menu bar item and click "Preferences…" — window appears
- [ ] Close the window, reopen from "Preferences…" — comes back
- [ ] Open Preferences, then click "Preferences…" again — existing window comes forward (no duplicate)
- [ ] All five sections are visible: General, Capture, Paste, Saved History, Privacy
- [ ] Window is resizable between 520x520 and 720x800

### Launch at Login

- [ ] Open Preferences, toggle "Launch at Login" on
- [ ] Quit the app
- [ ] Log out and back in (or restart) — confirm the app starts automatically
- [ ] Open Preferences, toggle "Launch at Login" off
- [ ] Confirm the toggle reflects the actual off state after reopening Preferences
- [ ] Note: Launch at Login may require a properly signed .app bundle to register reliably. An unsigned SwiftPM executable run directly may report "Not available (app not recognized as a login item)". This is expected for local dev builds.

### Capture Settings

- [ ] In Preferences > Capture, toggle capturing off ("Paused")
- [ ] Copy text in another app — confirm it is NOT captured
- [ ] Toggle capturing back on ("Capturing")
- [ ] Copy text — confirm it IS captured
- [ ] Confirm the menu bar label updates to match (Pause Capture / Resume Capture)
- [ ] "Manage Excluded Apps…" opens the Excluded Apps window
- [ ] "Clear Current Session…" shows the confirmation alert

### Paste Settings

- [ ] In Preferences > Paste, switch to "Copy Only"
- [ ] Confirm the menu bar reflects "Paste Mode: Copy Only"
- [ ] Switch to "Automatic Paste"
- [ ] If Accessibility is not granted: confirm "Automatic Paste: Permission Needed" appears and "Enable Automatic Paste…" button is visible
- [ ] Click "Enable Automatic Paste…" — System Settings opens to Privacy & Security > Accessibility
- [ ] After granting Accessibility (may require relaunch): confirm "Automatic Paste: Available" appears
- [ ] Confirm Copy Only mode still works without Accessibility

### Saved History

- [ ] Save an item from the Quick Switcher
- [ ] Reopen Preferences — saved count and storage size update
- [ ] "Open Saved History…" opens the Saved History window
- [ ] "Clear Saved History…" shows the confirmation alert
- [ ] "Reveal Storage in Finder" opens a Finder window at the Application Support folder
- [ ] Storage path is shown in small text and is selectable

### Privacy

- [ ] "Open Privacy Notice…" opens the privacy/onboarding window
- [ ] "Clear All Data…" shows the strong confirmation alert
- [ ] After Clear All Data: confirm onboarding resets, capture stops, "Complete Setup…" appears in the menu bar
- [ ] Confirm the Preferences window closes after Clear All Data

### Regression (Phase 7)

- [ ] Quick Switcher still opens (Cmd+Shift+V)
- [ ] App exclusions still work before content read
- [ ] Saved history survives relaunch
- [ ] Current session clears on quit
- [ ] Storage status in Saved History window still updates
- [ ] Copy Only remains the default paste mode
- [ ] Automatic Paste remains opt-in
- [ ] No AX prompt fires on app launch or just from opening Preferences

---

## Phase 11A Alpha QA Workflow

> **Phase 11A** executes the signed alpha QA template and prepares the app for external alpha testing. No new features or capture types.

### QA results and resources

- **QA Results:** [QA/Results-Phase-11A-Alpha-0.1.0.md](QA/Results-Phase-11A-Alpha-0.1.0.md) — 20/22 sections PASS, 0 FAIL, signing/notarization BLOCKED
- **Tester Instructions:** [Release/Alpha-0.1.0-Tester-Instructions.md](Release/Alpha-0.1.0-Tester-Instructions.md) — install, first launch, usage, troubleshooting, known limitations, uninstall
- **Release Notes:** [Release/Alpha-0.1.0-Release-Notes.md](Release/Alpha-0.1.0-Release-Notes.md) — version/build/commit, feature summary, QA status, known limitations

### Local release rehearsal

```bash
./Scripts/release/build-release.sh
./Scripts/release/make-dmg.sh
./Scripts/release/verify-release.sh
./Scripts/install-local-qa.sh
```

All scripts should succeed. The DMG is ad-hoc signed and works on the build machine.

### Release-blocker triage criteria

| Priority | Criteria |
|---|---|
| **P0** | App cannot launch, app crashes, clipboard capture broken, Quick Switcher unusable, Copy Only broken, Clear All Data broken, signed/notarized app cannot pass basic launch, Accessibility flow impossible to recover |
| **P1** | Automatic Paste unreliable after permission grant, Launch at Login broken in signed build, shortcut customization breaks global hotkey, saved history corruption, file/HTML/RTF pasteback breaks plain-text fallback, uninstall/reset instructions wrong |
| **P2 (defer)** | Visual polish, minor wording issues, target-app-specific formatting differences, Finder pasteback limitations (documented), unsupported app quirks, image/PDF/blob requests |

Only P0/P1 issues should be fixed in Phase 11A. P2 issues are documented as known limitations.

### Second Mac / clean user QA

For the most realistic alpha testing:

1. Test on a **second Mac** (different Apple ID, no prior app installation)
2. Or create a **clean macOS user account** on the same Mac
3. Or use a **fresh macOS VM** if available

Focus areas:
- First launch and onboarding
- Gatekeeper behavior (right-click > Open for ad-hoc builds)
- Accessibility permission grant flow
- Launch at Login from a clean state
- Saved history path creation (fresh Application Support directory)
- Uninstall/reset instructions verification

If second-Mac QA is not available, record as **BLOCKED** in the QA results.

## Phase 11 Signed Alpha — Release Script Verification

> **Phase 11** hardens the signed alpha distribution flow. All scripts that
> require credentials exit clearly when credentials are absent. All local-safe
> scripts run without credentials.

### Phase 12 — Design Only (No QA Required)

> **Phase 12** is a design-only phase for image/PDF/blob capture. No runtime
> implementation was performed. No manual runtime QA is required for image,
> PDF, or blob capture at this stage.

---

## Phase 15 — Storage Management and Blob Maintenance

> **Phase 15** adds storage visibility, blob integrity audit, orphan cleanup,
> missing blob handling, storage diagnostic reports, and clearer storage warnings.
> No new capture types or formats.

### Automated Tests Added (Phase 15)

- `Phase15Tests` (52 tests) — StorageInspector breakdown snapshots (empty storage,
  text-only, image/PDF counts, mixed counts, blob byte summation, thumbnail size,
  missing/orphan blob counts, warning levels normal/warning/critical),
  BlobIntegrityAuditor audit (no blobs, referenced exists/missing, orphan detection,
  invalid path rejection, thumbnail tracking, orphan byte count), isUnsafePath
  checks, cleanup (delete orphan, do not delete referenced, safe when directory
  missing, confined to blob directory), PreferencesVM dashboard state,
  save/delete/clear regression for all 7 capture types (plain text, URL, file
  reference, rich text, HTML, image, PDF), shortcut and Accessibility regression.

### New Components

- `StorageBreakdownSnapshot` — rich breakdown by kind, byte counts, warning level
- `StorageWarningLevel` — normal / warning / critical with messages
- `BlobIntegrityAuditor` — compares SwiftData records to Blobs/ files
- `BlobIntegrityReport` — referenced/missing/orphan paths, invalid paths
- `BlobCleanupResult` — deleted count, freed bytes, failed paths
- `StorageInspector.breakdown()` — builds breakdown from entries + audit

### Storage Dashboard (Preferences)

- [ ] Open Preferences → Storage section
- [ ] Confirm saved item counts shown: text-like, images, PDFs
- [ ] Confirm size breakdown: metadata store, image blobs, PDF blobs, thumbnails, total
- [ ] Confirm warning messages appear when applicable (blob size, orphans, missing)
- [ ] Click Refresh Storage — counts and sizes update
- [ ] Click Reveal Storage in Finder — Application Support folder opens
- [ ] Click Copy Diagnostic Report — paste into TextEdit to verify report content
- [ ] Report contains: app version, storage paths, counts, sizes, integrity, privacy notes

### Orphan Blob Cleanup

- [ ] Save an image or PDF
- [ ] Manually create a fake file in the Blobs/ directory (e.g. `touch ~/Library/Application\ Support/com.local.clipboard-manager-all-in-one/Blobs/fake.bin`)
- [ ] Open Preferences → Storage
- [ ] Confirm "Unused blob files were found" warning appears
- [ ] Confirm "Clean Up Orphan Blobs…" button is visible
- [ ] Click Clean Up Orphan Blobs…
- [ ] Confirm confirmation alert shows orphan count and size
- [ ] Click Clean Up — confirm fake file is deleted
- [ ] Confirm referenced blobs remain (saved items still work)

### Missing Blob Handling

- [ ] Save an image or PDF
- [ ] Manually delete the blob file from Blobs/ (keep the saved record)
- [ ] Open Saved History
- [ ] Confirm "Image — Missing file" or "PDF — Missing file" is shown
- [ ] Confirm Copy and Paste buttons are disabled
- [ ] Confirm Delete still works (removes the metadata record)
- [ ] Open Preferences → Storage
- [ ] Confirm "Some saved items are missing their backing files" warning appears
- [ ] Click Open Saved History to Review → confirm it opens Saved History

### Storage Warning Thresholds

- [ ] Blob storage warning at 250 MB (advisory, no automatic deletion)
- [ ] Blob storage critical at 1 GB (advisory, no automatic deletion)
- [ ] Thresholds configurable via SettingsManager (UserDefaults)
- [ ] Saved History item count warning unchanged (1000 items default)
- [ ] No automatic deletion at any threshold

### Saved History Footer

- [ ] With text-only saved items: footer shows "N saved items • X on disk"
- [ ] With images/PDFs saved: footer shows "N saved items • X on disk including Y MB images/PDFs"
- [ ] Footer updates after save/delete operations

### Clear / Delete Behavior

- [ ] Clear Saved History: deletes all saved records and referenced blobs best-effort
- [ ] Clear All Data: deletes Blobs directory and recreates it
- [ ] Delete individual saved item: deletes blob and thumbnail best-effort
- [ ] Orphan blobs after Clear Saved History: can be cleaned via Clean Up Orphan Blobs

### Privacy / Storage Implications

- [ ] No secure deletion claimed
- [ ] No automatic deletion of user data
- [ ] No file contents inspected during audit
- [ ] No image/PDF data dumped in diagnostic report
- [ ] No network activity
- [ ] Storage warnings are advisory only
- [ ] Explicit-save model unchanged (no auto-persist)

### Regression (Phase 15)

- [ ] Plain text capture unchanged
- [ ] URL capture unchanged
- [ ] File reference capture unchanged
- [ ] Rich text / HTML capture unchanged
- [ ] Image capture unchanged
- [ ] PDF capture unchanged
- [ ] Shortcut customization persists
- [ ] Star click save still works
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Clear All Data resets everything
- [ ] 752 tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

---

## Phase 15A QA Workflow — Storage Management QA Hardening

> **Phase 15A** validates and hardens real-world storage behavior for saved text,
> URLs, file references, rich text, HTML, images, and PDFs. No new capture types
> or formats.

### QA Results

- **QA Results:** [QA/Results-Phase-15A-Storage-QA.md](QA/Results-Phase-15A-Storage-QA.md)

### Saved Kind Matrix (Manual QA)

| Kind | Save | Counts in Dashboard | Delete | Copy | Paste |
|------|------|--------------------|--------|------|-------|
| Plain text | [ ] | [ ] | [ ] | [ ] | [ ] |
| URL | [ ] | [ ] | [ ] | [ ] | [ ] |
| File reference | [ ] | [ ] | [ ] | [ ] | [ ] |
| Rich text | [ ] | [ ] | [ ] | [ ] | [ ] |
| HTML | [ ] | [ ] | [ ] | [ ] | [ ] |
| Image | [ ] | [ ] | [ ] | [ ] | [ ] |
| PDF | [ ] | [ ] | [ ] | [ ] | [ ] |

### Missing Blob Test (Manual QA)

1. Save an image and a PDF
2. Quit app
3. Manually delete one saved blob file from `~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/`
4. Relaunch app
5. Open Saved History — confirm missing item shows `Missing file` state
6. Confirm Copy/Paste does not crash and buttons are disabled
7. Confirm Delete still removes metadata
8. Confirm storage dashboard reports missing blob count
9. Confirm diagnostic report mentions missing blob count

### Orphan Cleanup Test (Manual QA)

1. Save image/PDF items
2. Create a fake file inside `Blobs/` (e.g. `touch ~/Library/Application\ Support/.../Blobs/fake.bin`)
3. Open Preferences → Storage
4. Confirm orphan count appears with warning
5. Run Clean Up Orphan Blobs with confirmation
6. Confirm fake file is deleted, referenced blobs remain
7. Confirm saved image/PDF entries still paste
8. Confirm dashboard updates

### Path Safety Test (Manual QA)

- [ ] Relative path with `../` is rejected in audit
- [ ] Absolute path is rejected in audit
- [ ] Symlink inside Blobs/ pointing outside is not followed during audit
- [ ] Cleanup does not delete files outside Application Support
- [ ] Invalid saved blob path is reported in audit, not followed
- [ ] Missing invalid path does not crash

### Clear Saved History Test (Manual QA)

1. Save text, URL, rich text, HTML, image, PDF
2. Confirm dashboard shows all kinds
3. Clear Saved History
4. Confirm saved records removed
5. Confirm image/PDF blobs removed best-effort
6. Confirm orphan/missing counts update
7. Confirm current session behavior remains correct
8. Confirm onboarding/settings NOT reset by Clear Saved History

### Clear All Data Test (Manual QA)

1. Save multiple types
2. Add exclusion, change shortcut, enable Automatic Paste if possible
3. Add an orphan blob
4. Run Clear All Data
5. Confirm: saved records cleared, Blobs directory deleted best-effort, session cleared,
   saved markers reset, onboarding reset, exclusions cleared, paste mode reset to Copy Only,
   shortcut reset to default, storage dashboard reset, capture stops until onboarding acknowledged

### Diagnostic Report Privacy Test (Manual QA)

- [ ] Generated date included
- [ ] Storage paths included
- [ ] Item counts and kind breakdown included
- [ ] Missing/orphan blob counts included
- [ ] Warning level included
- [ ] Privacy notes included
- [ ] No raw clipboard text contents
- [ ] No image/PDF data or base64
- [ ] No OCR/text extraction mentions
- [ ] No secure deletion claim (disclaimer "No secure deletion is guaranteed" is acceptable)

### Storage Warning Threshold Test (Manual QA)

- [ ] Normal below 250 MB
- [ ] Warning at or above 250 MB
- [ ] Critical at or above 1 GB
- [ ] Warnings are advisory only — no automatic deletion
- [ ] Preferences shows readable warning
- [ ] Saved History footer not too noisy

### Regression Checklist (Phase 15A)

- [ ] Text save/delete
- [ ] URL save/delete
- [ ] File reference save/delete
- [ ] Rich text/HTML save/delete
- [ ] Image save/delete
- [ ] PDF save/delete
- [ ] Shortcut customization
- [ ] Accessibility diagnostics
- [ ] Star click save
- [ ] Copy Only
- [ ] Automatic Paste fallback
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

---

## Phase 14A — PDF QA Hardening

> **Phase 14A** hardens PDF capture through enhanced diagnostics, blob edge-case
> testing, pasteback hardening, and comprehensive regression tests. No new capture
> types or features.

### Automated Tests Added (Phase 14A)

- `Phase14ATests` (60 tests) — PasteboardDiagnostics PDF fields (pdfTypes, pdfByteCountByType,
  chosenPDFType, pdfWithinSessionCap, firstPDFTypeOrder), PDF detection priority
  edge cases (nil/empty PDF, unsupported type), PDF thumbnail aspect ratio and max
  dimension, multi-page page count, blob edge cases (missing blob read/delete,
  corrupted path, delete all when directory absent, total bytes with image+PDF),
  saved history blob/thumbnail cleanup (delete PDF entry, clear all removes both
  image and PDF blobs), storage inspector PDF inclusion, pasteback PDF hardening
  (PDF type on pasteboard, text fallback, page count in fallback, invalid data,
  missing blob graceful failure), PDF payload edge cases (zero/negative/large page
  counts, nil thumbnail), capture limits formatting, saved history entry PDF fields,
  privacy verification (no extracted text, no plain text with PDF content), and
  regression for all 7 capture types.

### PDF Diagnostics Fields

`PasteboardDiagnosticSnapshot` now includes:

- `hasPDF` — whether any known PDF type is on the pasteboard (Phase 14)
- `pdfTypes` — array of PDF UTIs present (com.adobe.pdf, public.pdf)
- `pdfByteCountByType` — dictionary of byte counts keyed by UTI
- `chosenPDFType` — which PDF type would be read (com.adobe.pdf > public.pdf priority)
- `pdfWithinSessionCap` — whether the chosen PDF is within the 25 MB session cap
- `firstPDFTypeOrder` — PDF types in first-item priority order

Usage:
```swift
let snap = PasteboardDiagnostics.snapshot()
print(snap.formatted())
```

No PDF data is dumped. Only UTIs and byte counts are reported.

### PDF Source Matrix (Manual QA)

| # | Source App | Copy Method | Expected Kind | Notes |
|---|-----------|------------|---------------|-------|
| 1 | Preview (Copy page) | Cmd+C on page | pdf | com.adobe.pdf type |
| 2 | Preview (Select All, Copy) | Cmd+A, Cmd+C | pdf | Full PDF data |
| 3 | Safari (Copy PDF content) | If browser copies PDF | pdf | May vary by browser |
| 4 | Mail (Copy PDF attachment) | Copy from Mail | pdf | |
| 5 | Notes (Copy PDF content) | Copy from Notes | pdf | |
| 6 | Finder (Copy PDF file) | Cmd+C on PDF file | fileReference | Must remain fileReference |
| 7 | Generated single-page PDF | Copy from Preview | pdf | |
| 8 | Generated multi-page PDF | Copy from Preview | pdf | |
| 9 | TextEdit (Copy text) | Cmd+C | plainText | Must NOT be PDF |

### PDF Pasteback Target Matrix (Manual QA)

| # | Target App | Expected | Notes |
|---|-----------|----------|-------|
| 1 | Preview | PDF pastes or new document | Target-app dependent |
| 2 | Mail compose | PDF attachment | Typically accepts PDFs |
| 3 | Finder | PDF file created | Pastes as .pdf clipping |
| 4 | Notes | [PDF] text or attachment | Varies by Notes version |
| 5 | TextEdit (plain text) | [PDF] text only | Expected fallback |
| 6 | Safari | [PDF] text or paste | Browser-dependent |

### PDF Quick Switcher Checks (Manual QA)

- [ ] PDF entry shows "PDF" as title
- [ ] PDF entry shows page count and size in subtitle (e.g. "1 page • 245 KB")
- [ ] PDF entry shows doc.richtext icon (or first-page thumbnail if available)
- [ ] Star click saves PDF without pasting
- [ ] Row click copies/pastes PDF (depending on paste mode)
- [ ] Right-click context menu works for PDF entries

### PDF Save / Persistence Checks (Manual QA)

- [ ] Save PDF from Quick Switcher (star or Cmd+S)
- [ ] Quit and relaunch
- [ ] Open Saved History — saved PDF appears
- [ ] Copy saved PDF — pastes correctly
- [ ] Delete saved PDF — removed from history, blob file deleted
- [ ] Verify blob file exists in `Blobs/` for saved PDFs
- [ ] Verify no blob file in `Application Support` for unsaved PDFs

### PDF Blob Management Checks (Manual QA)

- [ ] Clear Saved History removes PDF blobs
- [ ] Clear All Data removes all blobs (PDF + image)
- [ ] Delete individual saved PDF removes its blob file
- [ ] Delete individual saved PDF removes its thumbnail
- [ ] Missing blob shows warning state, Copy/Paste disabled
- [ ] Blob storage size reflects PDF + image usage in Preferences
- [ ] Storage display updates after PDF save/delete

### PDF Size Limit Checks (Manual QA)

- [ ] Copy oversized PDF (> 25 MB) — confirm skipped (falls back to text if available)
- [ ] Save oversized PDF — confirm error message shown

### PDF Thumbnail / Page Count Checks (Manual QA)

- [ ] Single-page PDF shows "1 page"
- [ ] Multi-page PDF shows correct page count
- [ ] Thumbnail generated for first page
- [ ] Thumbnail preserves aspect ratio
- [ ] Thumbnail capped at 256px max dimension
- [ ] Invalid PDF returns nil thumbnail (no crash)
- [ ] Invalid PDF returns nil page count (no crash)
- [ ] Huge page dimensions do not crash
- [ ] Thumbnail failure does not block capture
- [ ] Page count failure does not block capture

### Privacy Verification (Manual QA)

- [ ] Finder PDF file copy remains file reference, NOT PDF blob
- [ ] No PDF text extraction or OCR performed
- [ ] No PDF content indexing
- [ ] No embedded image extraction
- [ ] No network activity
- [ ] Current session PDF disappears after quit
- [ ] Saved PDF persists only after explicit save
- [ ] Clear All Data removes blob directory best-effort
- [ ] No secure deletion claim

### Regression Checks (Phase 14A)

- [ ] Plain text capture unchanged
- [ ] URL capture unchanged
- [ ] File reference capture unchanged
- [ ] Rich text / HTML capture unchanged
- [ ] Image capture unchanged
- [ ] Shortcut customization persists
- [ ] Star click save still works
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Clear All Data resets everything
- [ ] 700 tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

---

## Phase 14 — PDF Capture QA

> **Phase 14** adds PDF clipboard capture. Manual QA covers PDF capture from various sources,
> pasteback, saved history persistence, privacy verification, and regression.

### PDF Capture Source Matrix

| # | Source App | Expected Kind | Notes |
|---|-----------|---------------|-------|
| 1 | Preview (Copy PDF page) | pdf | com.adobe.pdf type |
| 2 | Preview (Select All, Copy) | pdf | Full PDF data |
| 3 | Safari (Copy PDF link content) | pdf | If browser copies PDF data |
| 4 | Finder (Copy PDF file) | fileReference | Must NOT be PDF blob |
| 5 | TextEdit (Copy text) | plainText | Must NOT be PDF |

### PDF Pasteback Matrix

| # | Target App | Expected | Notes |
|---|-----------|----------|-------|
| 1 | Preview | PDF pastes or new document | Target-app dependent |
| 2 | Mail compose | PDF attachment | Typically accepts PDFs |
| 3 | Finder | PDF file created | Pastes as .pdf clipping |
| 4 | Notes | [PDF] text or attachment | Varies by Notes version |
| 5 | Plain text editor | [PDF] text only | Expected fallback |

### PDF Quick Switcher Checks

- [ ] PDF entry shows "PDF" as title
- [ ] PDF entry shows page count and size in subtitle (e.g. "1 page • 245 KB")
- [ ] PDF entry shows doc.richtext icon (or first-page thumbnail if available)
- [ ] Star click saves PDF without pasting
- [ ] Row click copies/pastes PDF (depending on paste mode)
- [ ] Right-click context menu works for PDF entries

### PDF Save / Persistence

- [ ] Save PDF from Quick Switcher (star or Cmd+S)
- [ ] Quit and relaunch
- [ ] Open Saved History — saved PDF appears
- [ ] Copy saved PDF — pastes correctly
- [ ] Delete saved PDF — removed from history, blob file deleted
- [ ] Verify blob file exists in `Blobs/` for saved PDFs
- [ ] Verify no blob file in `Application Support` for unsaved PDFs

### PDF Blob Management

- [ ] Clear Saved History removes PDF blobs
- [ ] Clear All Data removes all blobs (PDF + image)
- [ ] Delete individual saved PDF removes its blob file
- [ ] Missing blob shows warning state, Copy/Paste disabled
- [ ] Blob storage size reflects PDF + image usage in Preferences

### PDF Size Limits

- [ ] Copy oversized PDF (> 25 MB) — confirm skipped (falls back to text if available)
- [ ] Save oversized PDF — confirm error message shown

### Privacy Verification

- [ ] Finder PDF file copy remains file reference, NOT PDF blob
- [ ] No PDF text extraction or OCR performed
- [ ] No PDF content indexing
- [ ] No network activity
- [ ] Current session PDF disappears after quit
- [ ] Saved PDF persists only after explicit save
- [ ] Clear All Data removes blob directory best-effort
- [ ] No secure deletion claim

### Regression Checks (Phase 14)

- [ ] Plain text capture unchanged
- [ ] URL capture unchanged
- [ ] File reference capture unchanged
- [ ] Rich text / HTML capture unchanged
- [ ] Image capture unchanged
- [ ] Shortcut customization persists
- [ ] Star click save still works
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Clear All Data resets everything
- [ ] 640 tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

---

## Phase 13A — Image QA Hardening

> **Phase 13A** hardens image capture through enhanced diagnostics, blob edge-case
> testing, pasteback hardening, and comprehensive regression tests. No new capture
> types or features.

### Automated Tests Added (Phase 13A)

- `Phase13ATests` (47 tests) — PasteboardDiagnostics image fields, image detection
  priority, blob edge cases (missing blob, corrupted path, delete all with absent
  directory, clear all removes all blobs), pasteback hardening (original type,
  TIFF fallback, text fallback, missing blob, invalid data), regression for all
  existing capture types.

### Image Source Matrix (Manual QA)

| # | Source App | Expected Kind | Notes |
|---|-----------|---------------|-------|
| 1 | Screenshot (Cmd+Shift+Ctrl+4) | image | PNG pasteboard type |
| 2 | Preview (Copy) | image | May be TIFF or PNG |
| 3 | Safari (Copy Image) | image | PNG or JPEG |
| 4 | Notes (Copy Image) | image | PNG |
| 5 | Mail (Copy Image) | image | PNG or JPEG |
| 6 | Photos (Copy Image) | image | JPEG typically |
| 7 | Slack/Discord/Notion (Copy Image) | image | PNG typically |
| 8 | Finder (Copy Image File) | fileReference | Must NOT be image |

### Target App Pasteback Matrix (Manual QA)

| # | Target App | Expected | Notes |
|---|-----------|----------|-------|
| 1 | TextEdit (rich text) | Image pastes | May paste as image |
| 2 | Notes | Image pastes or text fallback | Target-app dependent |
| 3 | Mail compose | Image pastes | Typically accepts images |
| 4 | Preview | Image pastes | Opens image |
| 5 | Slack/Discord | Image pastes | Typically accepts PNG |
| 6 | Plain text editor | [Image] text only | Expected fallback |
| 7 | Finder | [Image] text only | No image paste destination |

### Pasteback Checks (Manual QA)

- [ ] Copy Only: image is on pasteboard after selecting from Quick Switcher
- [ ] Automatic Paste: image pastes into target app (if AX granted and app supports it)
- [ ] TIFF fallback present on pasteboard (verify with PasteboardDiagnostics)
- [ ] [Image] plain text fallback present on pasteboard
- [ ] Paste works from Saved History Copy button

### Saved Image Checks (Manual QA)

- [ ] Save image from Quick Switcher (star click or Cmd+S)
- [ ] Saved image appears in Saved History with thumbnail
- [ ] Copy saved image back to pasteboard from Saved History
- [ ] Paste saved image to target app
- [ ] Delete saved image removes it from Saved History
- [ ] Delete saved image removes blob file (verify with StorageInspector)
- [ ] Missing blob entry shows error/disabled state, not crash

### Blob Cleanup Checks (Manual QA)

- [ ] Clear Saved History removes all blobs
- [ ] Clear All Data removes Blobs directory
- [ ] Delete individual saved image removes its blob file
- [ ] Storage warning shown at 250 MB blob threshold in Preferences
- [ ] Blob storage size reflected in Preferences and Saved History footer

### Privacy Checks (Manual QA)

- [ ] No OCR performed on images (code audit confirms)
- [ ] No image analysis performed (code audit confirms)
- [ ] No network access (code audit confirms)
- [ ] No EXIF extraction beyond dimensions (code audit confirms)
- [ ] No automatic disk persistence for unsaved images (code audit confirms)
- [ ] Saved images persist only after explicit save (code audit confirms)
- [ ] Clear Current Session releases session image memory
- [ ] Clear Saved History deletes image blobs best-effort
- [ ] Clear All Data deletes Blobs directory best-effort
- [ ] No secure deletion claim (code audit confirms)

### Regression Checks (Phase 13A)

- [ ] Plain text capture still works
- [ ] URL capture still works
- [ ] File reference capture still works
- [ ] Rich text/HTML capture still works
- [ ] Shortcut customization persists
- [ ] Star click save still works
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Clear All Data resets everything
- [ ] 588 tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

### PasteboardDiagnostics Image Fields

`PasteboardDiagnosticSnapshot` now includes:

- `hasImage` — whether any known image type is on the pasteboard
- `imageTypes` — array of image UTIs present (public.tiff, public.png, public.jpeg, public.jpg)
- `imageByteCountByType` — dictionary of byte counts keyed by UTI
- `chosenImageType` — which image type would be read (TIFF > PNG > JPEG priority)
- `imageWithinSessionCap` — whether the chosen image is within the 10 MB session cap
- `firstItemImageTypeOrder` — image types in first-item priority order

Usage:
```swift
let snap = PasteboardDiagnostics.snapshot()
print(snap.formatted())
```

No image data is dumped. Only UTIs and byte counts are reported.

---

## Phase 12 — Design Only (No QA Required) (continued)
>
> Future QA areas for image/PDF/blob capture are listed in the design
> document: `Docs/Phase-12-Image-PDF-Blob-Design.md` (Section 14 — Testing
> Strategy). This includes unit tests for type detection, size caps, blob
> hash computation, blob file write/delete, missing blob handling, storage
> inspector, clear all data cleanup, saved history blob metadata, pasteboard
> writer image/PDF fallback, and omission reasons. Manual QA areas include
> image capture from Preview/Safari/Photos/screenshot, PDF capture, pasteback
> into various apps, save/persistence/delete/clear cycles, storage warnings,
> large image rejection, and privacy verification (no OCR, no network, no
> auto-persist, no metadata extraction).
>
> **No image/PDF/blob capture is implemented at runtime.** The current alpha
> still supports only plain text, URLs, file references, rich text, and HTML.

### Verified scripts (local-safe, no credentials needed)

| Script | Expected |
|--------|----------|
| `./Scripts/release/version-info.sh` | Prints version, build, commit, dirty/clean, min macOS |
| `./Scripts/release/build-release.sh` | Passes tests, builds staging app |
| `./Scripts/release/make-dmg.sh` | Creates versioned DMG with .sha256 checksum |
| `./Scripts/release/verify-release.sh` | Passes all checks on local build |
| `RELEASE_STRICT=1 ./Scripts/release/verify-release.sh` | Fails on unsigned (local builds are ad-hoc) |
| `./Scripts/install-local-qa.sh` | Installs to ~/Applications with ad-hoc signature |

### Credential-gated verification (exits cleanly without credentials)

| Script | Expected |
|--------|----------|
| `./Scripts/release/sign-app.sh` (no DEVID) | Exits with setup instructions |
| `./Scripts/release/notarize-dmg.sh Release/*.dmg` (no creds) | Exits with credential setup instructions |
| `./Scripts/release/create-signed-release.sh` (no DEVID) | Exits with setup instructions (no misleading artifact) |
| `ALLOW_UNNOTARIZED_ALPHA=1 ./Scripts/release/create-signed-release.sh` (no DEVID) | Exits at signing step (no misleading artifact) |

### What requires real credentials (not testable locally)

- `codesign` with a Developer ID Application certificate
- `notarytool submit` to Apple's notarization service
- `stapler staple` on a notarized DMG
- `spctl --assess` passing on a signed, notarized, stapled DMG

See [Release/README.md](Release/README.md) for the full signed release flow
and [QA/Manual-QA-Phase-11-Signed-Alpha.md](QA/Manual-QA-Phase-11-Signed-Alpha.md)
for the signed alpha QA template.

### Phase 11 regression

- [ ] `swift test` passes (488 tests)
- [ ] `./Scripts/build-app.sh` produces a valid .app bundle
- [ ] `./Scripts/release/build-release.sh` succeeds
- [ ] `./Scripts/release/version-info.sh` prints correct info
- [ ] `./Scripts/release/make-dmg.sh` creates DMG with version+build in filename and .sha256
- [ ] `./Scripts/release/verify-release.sh` passes on local build
- [ ] `RELEASE_STRICT=1 ./Scripts/release/verify-release.sh` correctly flags ad-hoc signature as FAIL
- [ ] `./Scripts/install-local-qa.sh` installs successfully
- [ ] Signing script exits cleanly without DEVELOPER_ID_APPLICATION
- [ ] Notarization script exits cleanly without credentials
- [ ] End-to-end script exits cleanly without Developer ID cert
- [ ] No new dependencies
- [ ] No generated release artifacts committed (.dmg, manifest.json, .sha256, staging/, dmg-staging/, notary-logs/)
- [ ] `Release/manifest.example.json` IS committed (format reference)
- [ ] App still launches and captures clipboard after rebuild

---

## Phase 7.5 Release QA

Phase 7.5 adds release tooling (signing, notarization, DMG packaging, verification)
and a structured manual QA results template. No user-facing features changed.

Full results template: [QA/Manual-QA-Phase-7.5.md](QA/Manual-QA-Phase-7.5.md)

### Release scripts

The scripts live in `Scripts/release/`. They are safe to run locally — signing
and notarization exit cleanly with instructions if credentials are absent.

| Script | Purpose |
|--------|---------|
| `build-release.sh` | Runs swift test + build-app.sh, copies app to Release/staging/ |
| `version-info.sh` | Prints version, build, commit, dirty/clean metadata |
| `sign-app.sh` | Signs with Developer ID Application + Hardened Runtime (requires `DEVELOPER_ID_APPLICATION`) |
| `make-dmg.sh` | Creates a compressed read-only DMG with Applications symlink + SHA-256 checksum |
| `notarize-dmg.sh` | Submits DMG to Apple via notarytool (requires credentials) |
| `staple-and-verify.sh` | Staples notarization ticket, validates with spctl + codesign |
| `verify-release.sh` | Verifies bundle structure, signature, entitlements, frameworks, DMG |
| `create-signed-release.sh` | End-to-end flow: test→build→sign→DMG→notarize→staple→manifest |

See [Release/README.md](Release/README.md) for the full signed release flow.

### Unsigned local QA

Run the release build and verification on an unsigned build:

```bash
./Scripts/release/build-release.sh
./Scripts/release/verify-release.sh
```

Expected for unsigned local builds:
- verify-release.sh reports unsigned or ad-hoc signature (INFO, not FAIL)
- No network entitlements present
- get-task-allow absent (Hardened Runtime compatible entitlements file exists)
- No embedded frameworks
- No generated artifacts committed in Release/

To enforce strict release gating (fail on unsigned):
```bash
RELEASE_STRICT=1 ./Scripts/release/verify-release.sh
```

### Signing / notarization verification

Actual code signing and notarization require real Apple Developer credentials
and cannot be fully tested in CI or local without them.

What can be verified without credentials:
- The entitlements file (`Resources/Entitlements.plist`) is valid and minimal
- `sign-app.sh` exits with a clear error if `DEVELOPER_ID_APPLICATION` is unset
- `sign-app.sh` exits with a clear error if no Developer ID cert is in the keychain
- `notarize-dmg.sh` exits with setup instructions if credentials are absent
- `verify-release.sh` correctly reports signature status for unsigned builds

What requires real credentials:
- `codesign` with a Developer ID Application certificate
- `notarytool submit` to Apple's notarization service
- `stapler staple` on a notarized DMG
- `spctl --assess` passing on a signed, notarized, stapled DMG

To test signing/notarization with real credentials, follow the flow in
[Release/README.md](Release/README.md).

### Entitlements checklist

- [ ] `Resources/Entitlements.plist` exists and is valid XML
- [ ] No `com.apple.security.get-task-allow`
- [ ] No `com.apple.security.network.*` entitlements
- [ ] No App Sandbox entitlements (app is intentionally not sandboxed)
- [ ] No Accessibility / Input Monitoring entitlements (these are TCC permissions, not entitlements)
- [ ] Accessibility is granted by the user in System Settings, documented in README

### Phase 7.5 regression

- [ ] `swift test` passes (177 tests)
- [ ] `./Scripts/build-app.sh` produces a valid .app bundle
- [ ] `./Scripts/release/build-release.sh` succeeds
- [ ] `./Scripts/release/verify-release.sh` passes on the unsigned local build
- [ ] App still launches and captures clipboard after rebuild
- [ ] No new dependencies added

---

## Phase 8A Manual QA

Phase 8A fixes a Quick Switcher interaction bug: in Automatic Paste mode,
clicking the star/save control used to also trigger the row's primary
paste action, pasting the item into the previously active app.

The fix: the row body and the star are now sibling controls with
independent hit targets. The star never calls PasteboardWriter,
PasteController, or FloatingPanelController.hide().

> **Regression: star click must not trigger paste.**

### Row click target separation (Copy Only mode)

- [ ] Set Paste Mode to Copy Only
- [ ] Open Quick Switcher with Cmd+Shift+V
- [ ] Move cursor over a row body, click the text/preview area
- [ ] Confirm the item is copied to the clipboard
- [ ] Confirm the panel shows a brief "Copied" confirmation and then closes
- [ ] Open the Quick Switcher again
- [ ] Click the star icon on a row (not the row body)
- [ ] Confirm "Saved" feedback appears in the footer
- [ ] Confirm the panel stays open
- [ ] Confirm no copy or paste is triggered (clipboard is unchanged)
- [ ] Click the same star again
- [ ] Confirm "Removed from Saved" feedback appears
- [ ] Confirm the panel stays open
- [ ] Confirm no copy or paste is triggered

### Row click target separation (Automatic Paste + Accessibility)

- [ ] Set Paste Mode to Automatic Paste
- [ ] Grant Accessibility permission
- [ ] Open a text app (TextEdit) with the cursor in a text field
- [ ] Open Quick Switcher with Cmd+Shift+V
- [ ] Click a row body
- [ ] Confirm direct paste into the text field
- [ ] Confirm the panel hides immediately (no 0.9s confirmation)
- [ ] Open the Quick Switcher again
- [ ] Click the star icon on a row
- [ ] Confirm the saved state toggles (star fills or empties)
- [ ] Confirm "Saved" or "Removed from Saved" feedback appears
- [ ] Confirm nothing is pasted into the text field
- [ ] Confirm the panel stays open
- [ ] Repeat: click the same star again
- [ ] Confirm toggles back, no paste, panel still open

### Row click target separation (Automatic Paste without Accessibility)

- [ ] Set Paste Mode to Automatic Paste
- [ ] Revoke Accessibility (or test on a system without it)
- [ ] Open Quick Switcher
- [ ] Footer hint should mention "Accessibility needed for automatic paste"
- [ ] Click a row body
- [ ] Confirm the item is copied, no paste occurs
- [ ] Click a star
- [ ] Confirm toggle works, no copy or paste

### Keyboard behavior (regression)

- [ ] Open Quick Switcher
- [ ] Press Down/Up — selection moves
- [ ] Press Cmd+S — saved state toggles, no paste
- [ ] Press Return — primary action runs (copy or paste depending on mode)
- [ ] Press Escape — panel closes

### Visual affordances

- [ ] Filled star (yellow) clearly distinct from empty star (gray)
- [ ] Star icon has a clear hit target of at least 28x28 (visually inspectable)
- [ ] Hovering the star shows a native cursor / highlight
- [ ] Selected row highlight does not make the star hard to see
- [ ] Star is visible at all times (not hidden aggressively) so discoverability is preserved
- [ ] In Saved History window and Quick Switcher, the star color stays consistent

### Footer hints

- [ ] Copy Only mode: footer reads
      "Click item to copy \u{2022} Click star to save \u{2022} \u{2318}S saves selected"
- [ ] Automatic Paste + Accessibility: footer reads
      "Click item to paste \u{2022} Click star to save \u{2022} \u{2318}S saves selected"
- [ ] Automatic Paste without Accessibility: footer reads
      "Click item to copy \u{2014} Accessibility needed for automatic paste \u{2022} Click star to save"
- [ ] Hints do not overlap or get cut off at 420px panel width
- [ ] When a save action occurs, the footer briefly shows "Saved" or "Removed from Saved"
      in the left slot (item count is hidden during feedback)
- [ ] Feedback clears after ~1.5 seconds
- [ ] Panel does NOT close when feedback appears

### Context menu

- [ ] Right-click a row body
- [ ] Confirm a context menu appears with: "Copy" (or "Paste"), "Save to Saved History" / "Remove from Saved History" (divider), "Delete from Current Session"
- [ ] Click "Copy"/"Paste" in the context menu — confirm primary action runs
- [ ] Click "Save to Saved History" — confirm saved state toggles, no paste, panel stays open
- [ ] Click "Remove from Saved History" — confirm saved state toggles, no paste, panel stays open
- [ ] Click "Delete from Current Session" — confirm the row disappears from the list
- [ ] Verify that "Delete from Current Session" only removes the session row,
      not the saved record (Saved History window still shows the item if it was saved)
- [ ] Right-click the star icon
- [ ] Confirm a smaller context menu appears with "Save to Saved History" /
      "Remove from Saved History" only
- [ ] Confirm it does NOT include the primary action or delete

### Accessibility (VoiceOver)

- [ ] Enable VoiceOver (Cmd+F5)
- [ ] Open Quick Switcher
- [ ] Move focus to a row body — hear "Copy clipboard item" (Copy Only) or
      "Paste clipboard item" (Automatic Paste) as the label
- [ ] Hear the hint "Copies this item to the clipboard" or
      "Pastes this item into the previously active app if possible"
- [ ] Move focus to the star — hear "Save item" or "Remove from Saved History"
- [ ] Hear the hint "Saves this clipboard item to Saved History without pasting it"
      (or the removal hint)
- [ ] Activate the row body — confirm primary action runs
- [ ] Activate the star — confirm save toggle runs, no paste

### Regression (Phase 8A)

- [ ] Copy Only still writes to the clipboard on selection
- [ ] Automatic Paste still triggers direct paste on selection
- [ ] Automatic Paste falls back to copy-only when AX missing
- [ ] Quick Switcher opens with Cmd+Shift+V
- [ ] Saved count in menu bar still updates when items are saved/unsaved
- [ ] Saved History window still shows saved items after a save from the Quick Switcher
- [ ] No new dependencies
- [ ] No new entitlements
- [ ] `swift test` passes
- [ ] `./Scripts/release/verify-release.sh` still passes

---

## Phase 9 Manual QA — URL and File Reference Capture

> **New:** URL detection from pasteboard URL types and plain text, file-reference
> capture from Finder file URL copies. Kind-aware row display (link, doc, folder
> icons). Saved history persists URL/file-reference metadata.

### URL Capture

- [ ] Copy a URL from Safari's address bar (select the URL, press Cmd+C)
- [ ] Open Quick Switcher (Cmd+Shift+V)
- [ ] Confirm a link-style row appears (link icon + URL text)
- [ ] Select it in Copy Only mode
- [ ] Paste manually into TextEdit — confirm the URL pastes correctly
- [ ] Copy a plain text sentence (e.g. "hello world")
- [ ] Confirm it remains plain text (text icon), not detected as a URL

### URL Save / Persistence

- [ ] Save a captured URL (star icon or Cmd+S)
- [ ] Quit and relaunch the app
- [ ] Open Saved History
- [ ] Confirm the saved URL remains
- [ ] Search by hostname (e.g. "example") — confirm it matches
- [ ] Search by path segment — confirm it matches

### File Reference Capture

- [ ] In Finder, select a file and press Cmd+C
- [ ] Open Quick Switcher
- [ ] Confirm a file-reference row appears (doc icon + filename)
- [ ] Select it in Copy Only mode
- [ ] Paste manually into TextEdit — path or file reference text appears
- [ ] Copy a folder in Finder
- [ ] Confirm Quick Switcher shows a folder-like row

### File Reference Save / Persistence

- [ ] Save a file-reference entry (star icon or Cmd+S)
- [ ] Quit and relaunch
- [ ] Open Saved History — confirm the file reference remains
- [ ] Search by filename — confirm it matches

### Privacy

- [ ] Confirm copying a file does NOT read or store file contents
- [ ] Confirm no blobs are created (check Application Support directory)
- [ ] Confirm current session clears on quit

### Regression

- [ ] Shortcut customization still persists in Preferences
- [ ] Quick Switcher star click still does not paste
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] App exclusions still skip before content read
- [ ] Clear All Data still resets everything
- [ ] Existing plain-text saved entries still display correctly

---

## Phase 9A Manual QA — URL and File Reference Hardening

> **Phase 9A:** Capture priority refinement, file-reference detection hardening,
> pasteboard diagnostics, preview polish, and multi-file support.

### Capture Priority

- [ ] Copy a file in Finder — confirm file reference is captured (not detected as URL)
- [ ] Copy text in TextEdit — confirm plain text is captured
- [ ] Copy URL from browser — confirm URL is captured with link icon
- [ ] Copy a URL in TextEdit (as plain text) — confirm URL is detected and captured with link icon
- [ ] Copy multiple files in Finder while a URL is also on pasteboard — confirm file references win

### URL Detection Polish

- [ ] http://localhost:3000 detected as URL
- [ ] http://127.0.0.1:3000 detected as URL
- [ ] http://[::1]:3000 detected as URL (IPv6 loopback)
- [ ] URL with query string and fragment works
- [ ] Percent-encoded paths detected correctly
- [ ] Naked domains (example.com without http://) remain plain text
- [ ] Sentences containing URLs remain plain text

### URL Preview Polish

- [ ] URL title shows host (e.g. "example.com")
- [ ] URL subtitle shows full URL
- [ ] Link icon displayed for all URL entries

### File Reference Preview Polish

- [ ] Single file: icon = doc, title = filename, subtitle = parent path
- [ ] Folder: icon = folder
- [ ] Multiple files: icon = doc.on.doc (stacked), title = "N file references", subtitle = first filename
- [ ] Accessibility labels read correctly ("URL clipboard item", "File reference clipboard item", "Multiple file references")

### Pasteboard Diagnostics

- [ ] Build debug app: PasteboardDiagnostics.snapshot() returns changeCount, itemCount, itemTypes
- [ ] formattedSnapshot() produces readable multi-line output
- [ ] Diagnostics do not read file contents
- [ ] Diagnostics do not fetch URLs

### Multi-File Saved History

- [ ] Save multiple file references — all file URLs persist
- [ ] Search by any filename in multi-file entry works
- [ ] Search by parent path works
- [ ] SavedHistoryEntry.fileURLStrings helper splits newline-separated URLs correctly
- [ ] SavedHistoryEntry.fileNames helper extracts filenames

### File Reference Pasteboard Writing

- [ ] Paste single file reference — Finder-compatible NSURL written
- [ ] Paste multiple file references — all NSURL objects written
- [ ] Plain-text fallback contains expected path(s)
- [ ] Malformed file URL gracefully falls back
- [ ] No file contents read during paste-back

### Privacy Verification

- [ ] No blobs created for URL entries
- [ ] No blobs created for file-reference entries
- [ ] No file contents read
- [ ] No URLs fetched
- [ ] Current session remains memory-only
- [ ] Saved history persists only explicit saves

### Regression (Phase 9A)

- [ ] Text capture unchanged
- [ ] Shortcut customization persists in Preferences
- [ ] Accessibility diagnostics compile/pass
- [ ] Star click still does not paste
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] App exclusions still skip before content read
- [ ] Clear All Data resets everything
- [ ] Onboarding still gates capture
- [ ] Quick Switcher opens with configured shortcut
- [ ] Saved History survives relaunch
- [ ] 346 tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

---

## Phase 8B Manual QA — Accessibility permission stability

> **Regression:** Automatic Paste must not get stuck showing permission
> missing after rebuild without clear recovery instructions. The
> Preferences window now shows the live diagnostic snapshot (bundle id,
> app path, signing class) and exposes a `tccutil reset` command the
> user can copy. The menu bar shows a "Paste Mode: …" status line and
> a "Refresh Accessibility Status" item.

### Live status in Preferences

- [ ] Open **Preferences → Paste**
- [ ] Confirm the status block shows:
      Mode, Accessibility (Granted / Permission Needed), Bundle ID, App path, Signing
- [ ] With Automatic Paste on and Accessibility granted: status reads "Automatic Paste is available."
- [ ] With Automatic Paste on and Accessibility not granted: status reads "Automatic Paste needs Accessibility permission." and the warning text mentions local build identity
- [ ] With Copy Only: status reads "Automatic Paste is off — Accessibility is not required." and no warning is shown
- [ ] Bundle ID line matches `com.local.clipboard-manager-all-in-one`
- [ ] App path line is the path the user launched from
- [ ] Signing line is one of "Developer ID", "Apple Development", "Ad-hoc", "Unknown"

### Live refresh

- [ ] Open System Settings → Privacy & Security → Accessibility, toggle the app off
- [ ] Return to the app, click **Refresh Status** in the Paste section
- [ ] Confirm the status block updates to "Permission Needed"
- [ ] Toggle the app back on in System Settings
- [ ] Click **Refresh Status** again
- [ ] Confirm the status block updates to "Granted"
- [ ] Alternatively: open Preferences, switch to another app, switch back — the window's `didBecomeKey` observer should refresh the status without an explicit click
- [ ] Quit and relaunch the app — the snapshot re-reads on startup, no stale state

### Stable local QA install

- [ ] Run `./Scripts/install-local-qa.sh`
- [ ] Confirm the script reports `Installed path: ~/Applications/ClipboardManagerAllInOne.app`, bundle id, and signing status
- [ ] Open `~/Applications/ClipboardManagerAllInOne.app`
- [ ] In Preferences, confirm App path reflects the new location
- [ ] Enable Automatic Paste and grant Accessibility
- [ ] Quit, reopen the same stable path
- [ ] Confirm Automatic Paste still works (no re-prompt)

### Rebuild behavior

- [ ] Run `./Scripts/build-app.sh`
- [ ] Re-run `./Scripts/install-local-qa.sh` (replaces the install)
- [ ] Open the stable path
- [ ] Confirm whether Accessibility persists:
  - If it does — done, no further action
  - If it does not — proceed to Reset recovery below
- [ ] If the grant was lost, look at the new diagnostic block in Preferences:
  - "Signing: Ad-hoc" → expected on local unsigned builds
  - "Signing: Developer ID / Apple Development" → unexpected, file an issue

### Reset recovery

- [ ] Run `./Scripts/dev/reset-accessibility-permission.sh --help` and confirm the help text matches the bundle id
- [ ] Run `./Scripts/dev/reset-accessibility-permission.sh` — confirm it prints the command it ran and next steps
- [ ] Quit the app
- [ ] Open `~/Applications/ClipboardManagerAllInOne.app`
- [ ] Enable Automatic Paste in Preferences
- [ ] Grant Accessibility in System Settings
- [ ] Confirm Automatic Paste now works
- [ ] If macOS requires a relaunch, quit and reopen — confirm Automatic Paste still works

### Optional development signing

- [ ] With an Apple Development or Developer ID Application certificate available in the login keychain, run:
      ```
      export LOCAL_CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)"
      ./Scripts/install-local-qa.sh
      ```
- [ ] Confirm the script reports `Signing: Apple Development` (or `Developer ID Application`)
- [ ] Open the installed app
- [ ] Grant Accessibility
- [ ] Rebuild, reinstall, reopen — confirm the grant persists across at least one rebuild
- [ ] If the cert is not present, the script should print a warning and continue with the existing ad-hoc signature

### Menu bar

- [ ] With Automatic Paste on and Accessibility not granted: menu shows "Paste Mode: Automatic Paste — Permission Needed"
- [ ] With Automatic Paste on and Accessibility granted: menu shows "Paste Mode: Automatic Paste"
- [ ] With Copy Only: menu shows "Paste Mode: Copy Only" and no Refresh item
- [ ] With Automatic Paste on: menu shows "Refresh Accessibility Status" — clicking it re-reads live trust and updates the status

### Fallback message

- [ ] With Automatic Paste on, Accessibility missing, build is ad-hoc:
      selecting an item shows "Copied — Accessibility permission may need to be re-granted for this build."
- [ ] With Automatic Paste on, Accessibility missing, build is signed:
      selecting an item shows "Copied — Automatic Paste needs Accessibility permission."
- [ ] No modal alert is shown during the paste flow

### Regression (Phase 8B)

- [ ] Copy Only still works without Accessibility
- [ ] Automatic Paste falls back to copy-only when AX is missing
- [ ] Automatic Paste actually pastes when AX is granted
- [ ] Quick Switcher star click still does not paste
- [ ] Saved History still saves, lists, searches, and clears correctly
- [ ] Clear All Data still works
- [ ] Launch at Login still toggles
- [ ] App exclusions still skip capture
- [ ] Onboarding still gates capture
- [ ] `swift test` passes
- [ ] `./Scripts/release/verify-release.sh` still passes
- [ ] `./Scripts/install-local-qa.sh` runs end-to-end and prints a stable path
- [ ] `./Scripts/dev/reset-accessibility-permission.sh` runs end-to-end and prints next steps

---

## Phase 10 Manual QA — Rich Text and HTML Capture

> **Phase 10:** Rich text and HTML capture as additional text representations.
> Formatted text is captured as one entry (not duplicate entries for plain+RTF+HTML).
> Plain text extracted via NSAttributedString import. Formatting preserved on pasteback
> with plain text fallback. 1 MB safety cap for formatted data.

### Rich Text (RTF)

- [ ] Open TextEdit, create a new Rich Text document
- [ ] Type some formatted text (bold, italic, different font sizes)
- [ ] Copy the text (Cmd+C)
- [ ] Open Quick Switcher (Cmd+Shift+V)
- [ ] Confirm a row appears with doc.richtext icon and plain text preview
- [ ] Confirm subtitle shows "Rich Text"
- [ ] Select the item in Copy Only mode
- [ ] Paste into a new TextEdit rich text document
- [ ] Confirm formatting is preserved (or at least plain text is pasted)
- [ ] Save the rich text entry (star or Cmd+S)
- [ ] Quit and relaunch
- [ ] Open Saved History — confirm rich text entry persists
- [ ] Copy/paste the saved rich text entry
- [ ] Confirm plain text preview/search works

### HTML

- [ ] Open Safari, navigate to a webpage
- [ ] Select and copy some formatted text (with links or bold text)
- [ ] Open Quick Switcher
- [ ] Confirm captured entry has doc.richtext icon or link icon (depending on source)
- [ ] Confirm subtitle shows "HTML" (if captured as HTML) or "Rich Text" (if RTF)
- [ ] Select the item in Copy Only mode
- [ ] Paste into TextEdit/Notes/Mail
- [ ] Confirm useful formatting or plain text fallback
- [ ] Save the HTML item
- [ ] Quit and relaunch
- [ ] Search the saved item by its text content
- [ ] Confirm it appears in search results

### Capture Priority

- [ ] Copy a file in Finder → confirm file reference is captured (not rich text)
- [ ] Copy a URL from Safari address bar → confirm URL is captured (not HTML)
- [ ] Copy formatted text from Safari page (with URLs embedded) → confirm rich text or HTML is captured
- [ ] Copy plain text from TextEdit → confirm plain text is captured

### Privacy

- [ ] Copy webpage content containing images
- [ ] Confirm no image blobs are created (check Application Support directory)
- [ ] Confirm no network fetch occurs (monitor with Activity Monitor or network proxy)
- [ ] Confirm no file contents are read
- [ ] Confirm no scripts are executed
- [ ] Confirm no external resources are loaded from HTML

### Saved History

- [ ] Save a rich text entry
- [ ] Confirm it appears in Saved History
- [ ] Save an HTML entry
- [ ] Confirm it appears in Saved History
- [ ] Search by the plain text content of a formatted entry
- [ ] Confirm it matches
- [ ] Delete a formatted entry from Saved History
- [ ] Confirm it is removed
- [ ] Clear Saved History
- [ ] Confirm all formatted entries are removed

### Regression (Phase 10)

- [ ] Plain text capture unchanged
- [ ] URL capture unchanged
- [ ] File reference capture unchanged
- [ ] Shortcut customization still persists in Preferences
- [ ] Star click still does not paste
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] App exclusions still skip before content read
- [ ] Clear All Data resets everything
- [ ] Onboarding still gates capture
- [ ] Quick Switcher opens with configured shortcut
- [ ] Saved History survives relaunch
- [ ] All tests pass
- [ ] Build succeeds
- [ ] Release verification passes
- [ ] Local QA install succeeds

---

## Phase 8C Manual QA — Shortcut Customization

> **New:** Global shortcut can be changed from Preferences. Default remains
> Cmd+Shift+V. Recorder is local to Preferences only — no global key
> interception, no Input Monitoring, no Accessibility required for the
> shortcut itself.

### Shortcut defaults

- [ ] Fresh app (or after Clear All Data) starts with Cmd+Shift+V
- [ ] Menu bar shows "Open Clipboard History" with Cmd+Shift+V shortcut
- [ ] Cmd+Shift+V opens the Quick Switcher

### Change shortcut

- [ ] Open Preferences → General → "Open Clipboard History"
- [ ] Click the shortcut recorder — shows "Press shortcut…"
- [ ] Press Cmd+Option+V
- [ ] Confirm recorder shows ⌘⌥V
- [ ] Confirm the menu bar "Open Clipboard History" now shows ⌘⌥V
- [ ] Confirm Cmd+Option+V opens the Quick Switcher
- [ ] Confirm old Cmd+Shift+V NO LONGER opens the Quick Switcher

### Invalid shortcuts

- [ ] Click recorder, press Shift+V — confirm rejected with error message
- [ ] Press Cmd+V — confirm rejected ("reserved for Paste")
- [ ] Press Cmd+Q — confirm rejected ("reserved for Quit")
- [ ] After rejection, confirm previous shortcut remains working

### Warning shortcut

- [ ] Press Cmd+Shift+V (the default) — confirm warning appears
      ("may conflict with Paste and Match Style")
- [ ] Confirm shortcut is still accepted despite warning

### Reset to default

- [ ] Set shortcut to Cmd+Option+V
- [ ] Click "Reset to Default"
- [ ] Confirm recorder shows ⌘⇧V
- [ ] Confirm menu bar shows ⌘⇧V
- [ ] Confirm Cmd+Shift+V opens the Quick Switcher again

### Persistence

- [ ] Set shortcut to Cmd+Option+V
- [ ] Quit the app
- [ ] Relaunch
- [ ] Open Preferences — confirm recorder shows ⌘Option+V
- [ ] Confirm menu bar shows ⌘Option+V
- [ ] Confirm Cmd+Option+V opens the Quick Switcher

### Clear All Data resets shortcut

- [ ] Set a custom shortcut
- [ ] Perform Clear All Data
- [ ] Acknowledge onboarding
- [ ] Open Preferences — confirm shortcut shows ⌘⇧V (default)
- [ ] Confirm Cmd+Shift+V opens the Quick Switcher

### Shortcut registration conflict

If possible, configure another app to use the same shortcut:

- [ ] Try to set a shortcut already owned by another app
- [ ] Confirm error message: "Shortcut unavailable — another app may already use …"
- [ ] Confirm previous shortcut remains working

### Regression (Phase 8C)

- [ ] Quick Switcher star click still does not paste
- [ ] Copy Only still works
- [ ] Automatic Paste still works / falls back
- [ ] Accessibility status still refreshes live
- [ ] Preferences still opens
- [ ] Clear All Data resets shortcut to default
- [ ] Saved History still works
- [ ] App exclusions still work
- [ ] `swift test` passes (235 tests)
- [ ] `./Scripts/build-app.sh` succeeds
- [ ] `./Scripts/release/verify-release.sh` still passes
- [ ] `./Scripts/install-local-qa.sh` runs end-to-end
