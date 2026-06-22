# Clipboard Manager All In One

Native macOS clipboard history manager. Local-first, no third-party dependencies, no network access, no analytics.

**Current app status:** Alpha 0.4.0 — External Alpha (Phase 17). All capture types (plain text, URL, file reference, rich text, HTML, images, PDFs) are implemented and tested. Storage dashboard, blob integrity audit, orphan cleanup, missing blob handling, and storage diagnostic reports are implemented and QA-hardened. Developer ID signing, notarization, and DMG packaging tooling is hardened and ready for credentialed use. QA results, tester instructions, and release notes are available. External alpha feedback intake system is in place.

**Signing/notarization status:** BLOCKED — awaiting Apple Developer ID credentials. All credential-gated scripts exit cleanly with setup instructions. Local ad-hoc builds work fully.

## What This App Does

A working clipboard history picker with privacy controls and app exclusions:

1. On first launch, a privacy notice explains what the app captures and how to control it
2. After acknowledging the notice, copy text anywhere — the app captures it in memory
3. Press `Cmd+Shift+V` — the Quick Switcher appears near your cursor
4. Click an item (or arrow + Return) — it becomes the current clipboard
5. Depending on your paste mode:
   - **Copy Only** (default): a brief "Copied — press Cmd+V to paste" confirmation appears
   - **Automatic Paste**: the app hides the switcher, reactivates your previous app, and simulates Cmd+V for you

Copy-only mode needs no special permission. Automatic Paste requires Accessibility because the app sends a synthetic Cmd+V into the previous app.

## Build & Run

```bash
# Run unit tests
swift test

# Build and create .app bundle
./Scripts/build-app.sh

# Launch
open .build/ClipboardManagerAllInOne.app
```

Or build without bundling:
```bash
swift build
.build/debug/ClipboardManagerAllInOne
```

## Current Scope (Phase 15A)

- Menu bar clipboard manager (LSUIElement, no Dock icon)
- Plain text, URL, file-reference, rich text, HTML, and image clipboard capture via `NSPasteboard.general.changeCount` polling
- Image capture: TIFF, PNG, JPEG pasteboard types. PDF capture: com.adobe.pdf, public.pdf pasteboard types. No GIF, HEIC, BMP, or arbitrary blobs.
- Capture priority: file references > URL type > image > PDF > rich text/RTF > HTML > plain text URL > plain text > none
- Rich text and HTML are alternative text representations — same copied content with formatting is one entry, not two
- 1 MB safety cap for formatted data (oversized RTF/HTML falls back to plain text)
- Plain-text extraction from RTF/HTML via NSAttributedString + conservative HTML fallback (no scripts, no images, no network)
- In-memory session history (max 100 items, oldest evicted on overflow)
- Quick Switcher panel (420x480, near cursor, keyboard-first)
- Kind-aware row display: link icon (URL), doc/folder/doc.on.doc icons (file refs), doc.richtext icon (rich text/HTML), text icon (plain text)
- URL preview: host name as title, full URL as subtitle
- File reference preview: filename + parent path for single files, "N file references" + first filename for multiple
- Rich text/HTML preview: plain text as title, "Rich Text" / "HTML" as subtitle
- URL detection from both pasteboard URL types and plain text (http/https only, no network requests)
- URL detection supports localhost, IPv4 loopback, IPv6 loopback, query strings, fragments
- Naked domains (without http://) remain plain text
- File reference capture from Finder/file URL pasteboard types (paths only, no file-content reads)
- Multiple file references stored as newline-separated strings in one entry
- Pasteback preserves formatting: rich text entries write RTF + HTML + plain text; HTML entries write HTML + plain text
- Explicit saved history backed by SwiftData (opt-in, kind-aware, text/URL/file-reference metadata)
- SavedHistoryEntry.fileURLStrings helper splits multi-file entries for search and display
- Explicit saved history backed by SwiftData (opt-in, text-only)
- Copy Only default paste mode (no permission needed)
- Optional Automatic Paste (requires Accessibility, opt-in)
- First-launch privacy acknowledgement (capture does not start until acknowledged)
- App exclusions (clipboard changes from excluded apps are skipped before content is read)
- Pause/resume capture
- Clear current session / clear saved history
- Clear All Data (resets session, saved history, exclusions, paste mode, onboarding)
- Image session entries are memory-only; saved images/PDFs use file-based blob storage outside SwiftData
- Blob files stored at ~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/
- Thumbnail generation (256px max) for image and PDF preview in Quick Switcher and Saved History
- Image pasteback with original UTI + TIFF fallback; PDF pasteback with com.adobe.pdf + [PDF] fallback
- Size caps: 10 MB session image, 25 MB session PDF, 25 MB saved image/PDF, 250 MB blob storage warning
- Storage status in Saved History window footer (item count + disk size + blob storage)
- Saved history size warning at 1000 items (non-blocking, no auto-prune)
- SwiftData failure surface: "Saved History Unavailable" when store cannot initialize
- Deduplication (same text copied twice is not added twice)
- Global shortcut via Carbon (customizable in Preferences, default Cmd+Shift+V)
- Lightweight Preferences window (General, Capture, Paste, Saved History, Privacy sections)
- Launch at Login via SMAppService.mainApp (opt-in, off by default)
- PasteboardDiagnostics developer utility for pasteboard state inspection

## Saved History

Saved history is an explicit, opt-in feature. Clipboard items are NOT automatically persisted.

- Items only reach disk when you explicitly save them from the Quick Switcher (star icon or Cmd+S).
- The current session remains memory-only and clears on quit.
- Saved items survive quit/relaunch.
- Saved history supports text, URLs, file references, rich text, HTML, images, and PDFs
- Saved image/PDF blobs stored as files outside SwiftData (SwiftData stores metadata only)
- Saved history has a storage dashboard in Preferences showing counts by kind, size breakdown, and warnings
- Blob integrity audit detects missing and orphan blob files
- Orphan blob cleanup with user confirmation
- Path safety: symlink traversal protection in all Blobs/ enumeration loops
- Storage diagnostic report (copyable from Preferences) includes counts, sizes, integrity, and privacy notes
- Diagnostic report does not include raw clipboard contents, image/PDF data, or base64
- Storage warnings at 250 MB (warning) and 1 GB (critical) — advisory only, no automatic deletion
- No secure deletion claim, no automatic deletion of user data
- Duplicate content is not saved twice — same text is de-duplicated by content hash.
- Saved items can be searched, deleted, or bulk-cleared from the Saved History window.
- The Saved History window footer shows item count and disk usage (e.g. "3 saved items - 4.0 KB on disk").
- A non-blocking warning appears when saved history exceeds 1000 items.

Storage location:

```
~/Library/Application Support/com.local.clipboard-manager-all-in-one/SavedHistory.store
```

Saved history is not encrypted beyond normal macOS account / FileVault protection. Clear Saved History deletes records but does not guarantee secure deletion.

## Quick Switcher

The Quick Switcher (Cmd+Shift+V) is the primary interface. Phase 8A
makes mouse interaction predictable and safe.

- **Click an item** to perform the primary action:
  - Copy Only mode → the item is copied to the clipboard; you press Cmd+V to paste
  - Automatic Paste (with Accessibility) → the item is pasted into the previously active app
- **Click the star** to save or unsave the item. The star is a separate
  control from the row body — clicking it never pastes, never copies, and
  never closes the panel.
- **Cmd+S** toggles saved state for the currently selected row.
- **Arrow keys** move selection, **Return** performs the primary action,
  **Escape** closes the panel.
- **Right-click a row** for a context menu with Copy/Paste, Save/Remove
  from Saved, and Delete from Current Session.

A transient "Saved" or "Removed from Saved" message appears in the
footer after a star click. The panel stays open and the cursor stays
where it is, so you can keep triaging items.

In Automatic Paste mode, the star behaves identically regardless of
whether Accessibility is granted: it always toggles saved state and
never attempts to paste.

## Clear All Data

"Clear All Data..." is a nuclear reset available from the menu bar. It clears:

- Current session (memory)
- Saved history records (SwiftData)
- Saved markers in session
- Onboarding / privacy acknowledgement
- App exclusions
- Paste mode (reset to Copy Only)
- Paused state (reset to false)

After clearing, clipboard capture does not restart until onboarding is acknowledged again. "Complete Setup..." appears in the menu bar.

Clear All Data does not delete app files, README, ARCHITECTURE.md, or the SwiftData backing store files while the container is open — it deletes records and resets settings. This does not guarantee forensic secure wipe.

## Not Implemented Yet (Deferred)

- Arbitrary blob / unknown UTI capture
- HEIC, GIF, BMP image format support
- OCR or image analysis
- Full image viewer
- EXIF metadata extraction
- File contents reading
- Webpage title fetching
- Collections, tags, favorites, iCloud sync
- Networking, analytics, crash reporting, Sparkle, Metal
- [x] Shortcut recorder (implemented in Phase 8C)
- [x] URL capture (implemented in Phase 9)
- [x] File-reference capture (implemented in Phase 9)
- [x] Rich text / HTML capture (implemented in Phase 10)
- Notifications
- Mac App Store build
- Auto-update / Sparkle

## Supported Capture Types

Phase 14 supports seven capture types with priority: file references > URL type > image > PDF > rich text/RTF > HTML > plain text URL > plain text.

| Kind | Icon | Capture Source | Storage |
|---|---|---|---|
| **Plain text** | `text.alignleft` | `public.utf8-plain-text`, `.string` | Full text in memory + saved history |
| **URL** | `link` | `.URL` pasteboard type, or text detected as http/https URL | URL string + string fallback in memory + saved history. Host shown as title, full URL as subtitle. |
| **File reference** | `doc` / `folder` / `doc.on.doc` | `.fileURL` pasteboard type (Finder copy) | File URL paths only — no file contents read or stored. Single files show filename + parent path. Multiple files show "N file references" + first filename. Stored as newline-separated URLs. |
| **Image** | `photo` | TIFF, PNG, JPEG pasteboard types | Original image data in memory (session). Saved images use file-based blob storage outside SwiftData. Thumbnail generated for preview. 10 MB session cap, 25 MB saved cap. TIFF fallback on pasteback. |
| **Rich text (RTF)** | `doc.richtext` | `.rtf` pasteboard type | RTF data + plain text fallback in memory + saved history. "Rich Text" subtitle. 1 MB cap. |
| **HTML** | `doc.richtext` | `.html` pasteboard type | HTML data + plain text fallback in memory + saved history. "HTML" subtitle. 1 MB cap. |



## Privacy

- Your clipboard history stays on your Mac.
- Nothing is sent to a server. No analytics, telemetry, cloud sync, or advertising code.
- Text clipboard contents are captured only after you acknowledge the privacy notice.
- The current session is memory-only. Quitting the app clears it completely. Current session images are held in memory only.
- Saved history is persistent and stored locally on disk. Only items you explicitly save are persisted.
- Saved images and PDFs are written to local blob files, not embedded in the database.
- Saved image/PDF blobs are stored at ~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/
- Saved history metadata is stored at ~/Library/Application Support/com.local.clipboard-manager-all-in-one/SavedHistory.store
- Saved history is not encrypted beyond normal macOS account / FileVault protection.
- No OCR or image analysis is performed on captured images.
- Clear Saved History deletes saved records and blob files, but secure deletion is not guaranteed.
- Clear All Data resets app settings, saved records, and deletes blob files, but does not guarantee forensic secure wipe.
- Excluded apps are skipped before clipboard contents are read.
- Automatic Paste requires Accessibility but is optional. Declining Accessibility does not break capture or copy-only behavior.
- No networking code exists in the codebase.
- URLs are not fetched — no page titles, no web requests, no internet access.
- File references store paths/URLs only — no file contents are read or stored.
- Finder image file copies remain file references — not image blob capture.
- Saved history supports text, URL, file-reference, rich text, HTML, and image metadata (kind-aware persistence).

## Preferences

Open **Preferences…** from the menu bar. The window has five sections:

- **General** — Launch at Login toggle, shortcuts to Saved History and the Privacy Notice.
- **Capture** — Capturing toggle (pause/resume), read-only session limit, Manage Excluded Apps, Clear Current Session.
- **Paste** — Paste Mode picker (Copy Only / Automatic Paste), live Accessibility status block (mode, trust, bundle id, app path, signing class) and three buttons: Open Accessibility Settings, Request Permission Again, Refresh Status. A "Copy Troubleshooting Command" button copies the exact `tccutil reset Accessibility <bundle-id>` line to the clipboard — the app does not run it.
- **Saved History** — saved item count, storage size, warning threshold, storage path, Open / Clear / Reveal in Finder.
- **Privacy** — short privacy summary and Clear All Data.

The Preferences window is intentionally lightweight. It exposes settings that already exist in the app — it does not add new product areas. No shortcut recorder, no collections, no iCloud sync.

## Launch at Login

Launch at Login is optional and off by default. Enable it from **Preferences → General → Launch at Login**.

- Uses `SMAppService.mainApp` (the modern macOS 13+ API). The legacy `SMLoginItemSetEnabled` is not used.
- `SMAppService` is the source of truth for the actual status. The toggle always reflects what macOS reports, not a cached value.
- Launch at Login is never enabled automatically — not on first launch, not after Clear All Data.

### Launch at Login does not work

Launch at Login requires macOS to recognize the app as a registrable login item. An unsigned SwiftPM executable run directly from `.build/debug/` is often not recognized — `SMAppService` reports `.notFound` and the toggle shows an error. To test Launch at Login fully, run the app from the `.app` bundle produced by `./Scripts/build-app.sh`. A properly signed Developer ID build will register reliably.

## Automatic Paste / Accessibility

**Copy Only mode** needs no Accessibility permission. The app writes to `NSPasteboard.general` and you paste manually with Cmd+V. Declining Accessibility does not break capture or copy-only behavior.

**Automatic Paste** needs Accessibility because the app sends a synthetic Cmd+V key event (CGEvent) into the previously active application. Without Accessibility trust, CGEvent.post does nothing and the paste fails silently — but the item is still copied to the clipboard.

**The global shortcut** (Cmd+Shift+V) does not need Accessibility or Input Monitoring. It uses the Carbon RegisterEventHotKey API, which is a stable legacy mechanism that does not require special permission.

The app asks for Accessibility permission only when you enable Automatic Paste from the menu or first attempt to use it. It never requests Accessibility at launch.

If permission is declined or not yet granted:
- No CGEvent is posted.
- The selected item is still copied to the clipboard.
- You can paste manually with Cmd+V.
- A "Enable Automatic Paste..." item appears in the menu bar, linking to System Settings.
- The confirmation in the Quick Switcher says "Copied — Automatic Paste needs Accessibility permission." For unsigned ad-hoc builds, it says "Copied — Accessibility permission may need to be re-granted for this build." instead.

Some apps may refuse synthetic paste events (e.g. certain sandboxed apps or security-focused input fields). In those cases, press Cmd+V manually after the item is copied.

**The Accessibility grant is not cached.** Every check calls `AXIsProcessTrusted()` afresh — the status bar can change at any moment. The Preferences → Paste section shows a live diagnostic block (mode, Accessibility state, bundle id, app path, signing class) plus a "Refresh Status" button. The same status is reflected in the menu bar's "Paste Mode: …" line and a "Refresh Accessibility Status" item.

**The Accessibility prompt is asynchronous.** When you call `AXIsProcessTrustedWithOptions` with the prompt option, macOS shows the prompt and the call returns immediately. Trust does not become `true` synchronously — you must grant it in System Settings, and on some macOS versions a relaunch is required.

**The app cannot grant itself Accessibility.** Only the user, via System Settings > Privacy & Security > Accessibility, can grant this. The app's only options are to open the settings pane or, as a last resort, suggest the `tccutil reset` command in the troubleshooting button.

### Automatic Paste permission troubleshooting

**Symptom:** You granted Accessibility, rebuilt the app, and the Preferences → Paste section now reads "Permission Needed" even though the toggle in System Settings > Privacy & Security > Accessibility appears enabled.

**Why:** macOS Accessibility grants are tied to the app's identity. After an unsigned or ad-hoc rebuild, macOS may treat the new build as a different binary, and the old grant no longer applies. The running app, the binary, and the on-disk path all need to match what macOS granted against.

**Stable local QA install:**

```bash
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

This builds the app, copies it to `~/Applications/ClipboardManagerAllInOne.app` (a stable path), and re-opens it from there. The grant is more likely to survive subsequent rebuilds because the bundle path no longer changes.

**Reset and re-grant:**

```bash
./Scripts/dev/reset-accessibility-permission.sh
```

This runs `tccutil reset Accessibility com.local.clipboard-manager-all-in-one` and prints next-step instructions. It does not edit the TCC database, does not use sqlite, and does not touch any system files. After running it:

1. Quit the app (Cmd+Q from the menu bar).
2. Reopen the app from a stable installed path (`~/Applications/ClipboardManagerAllInOne.app`).
3. Enable Automatic Paste in Preferences.
4. Grant Accessibility in System Settings > Privacy & Security > Accessibility.
5. Quit and relaunch the app if macOS requires it.

The same `tccutil reset …` command is available in Preferences → Paste as the "Copy Troubleshooting Command" button — clicking it copies the command to your clipboard so you can paste it into Terminal.

**Optional development signing (most stable):**

If you have an Apple Development or Developer ID Application certificate in your login keychain, sign the local QA install with it:

```bash
export LOCAL_CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)"
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

A real signature makes the Accessibility grant far more stable across rebuilds. Without a real certificate, the script preserves the existing ad-hoc signature and prints a warning — the app still works, but you may need to re-grant more often.

The app does not edit the TCC database, does not use sqlite to manipulate `TCC.db`, and does not ship Developer ID credentials.

## App Exclusions

You can exclude specific apps from clipboard capture:

- Use the menu bar's "Exclude \<App\> from Capture" action to exclude the last active app.
- Clipboard changes from excluded apps are skipped **before** clipboard contents are read — this is a privacy feature, not just a UI filter.
- Manage exclusions via "Manage Excluded Apps..." in the menu.
- Excluded apps persist across quit/relaunch.
- Unknown sources (no bundle identifier) are never excluded.

## Troubleshooting

**Cmd+Shift+V does not open the picker:**
Another app may already own that shortcut. Open the menu bar item and check for "Shortcut unavailable". You can still open the picker from "Open Clipboard History" in the menu.

**Launch at Login does not start the app:**
Launch at Login may require a proper signed `.app` bundle. An unsigned SwiftPM executable run directly is often not recognized by macOS as a login item. Run the app from the `.app` bundle produced by `./Scripts/build-app.sh`. If the toggle shows an error in Preferences, that is `SMAppService` rejecting the registration — see the Launch at Login section above.

**Automatic Paste does not paste automatically:**
- Accessibility permission may not be granted, or you may need to relaunch the app after granting it. See the Automatic Paste / Accessibility section above.
- After a rebuild, the Accessibility grant may be lost because the build is no longer the same binary. Install to a stable path and reset the grant — see the "Automatic Paste permission troubleshooting" section.
- Some apps ignore synthetic Cmd+V events. Press Cmd+V manually.

**No items appear after copying:**
- Make sure you have completed the first-launch privacy notice (check for "Complete Setup..." in the menu).
- Make sure capture is not paused (check the menu for "Resume Capture").
- Check that the source app is not excluded.
- The monitor polls every 0.5 seconds, so allow a brief moment after copying.

**macOS shows a pasteboard access banner:**
macOS 15.4+ may display a transient banner ("Clipboard Manager pasted from AppName") when the app reads clipboard contents. This is expected behavior.

**Saved History Unavailable:**
If SwiftData fails to initialize (disk full, permissions issue, corrupted store), the app falls back to memory-only mode. The menu shows "Saved History Unavailable" and saving from the Quick Switcher shows "Could not save item". Check Application Support permissions and available disk space. The rest of the app (capture, Quick Switcher, copy-only) continues to work.

## Pasteboard Privacy Note

The app distinguishes between:
- **changeCount polling** — a lightweight integer check that does NOT read clipboard content and does not trigger privacy indicators.
- **Content reads** — reading the actual string from the pasteboard, which may trigger the system banner on macOS 15.4+.

If a pasteboard read fails or returns nil (empty clipboard, non-text content, concealed content from password managers), the app logs a non-fatal message and continues without crashing.

## Completed Phases

- [x] Phase 0: Project skeleton
- [x] Phase 1: Menu bar app
- [x] Phase 2: Text clipboard monitor
- [x] Phase 3: In-memory session history
- [x] Phase 4: Quick Switcher + global shortcut
- [x] Phase 4.5: Copy-back selection behavior
- [x] Phase 4.6: MVP validation and hardening
- [x] Phase 5: Accessibility-gated direct paste-back
- [x] Phase 5.5: Privacy onboarding and app exclusions
- [x] Phase 6: Explicit saved history (SwiftData)
- [x] Phase 6.5: Storage polish, reliability, and manual QA hardening
- [x] Phase 7: Preferences window and Launch at Login
- [x] Phase 7.5: Release signing, notarization prep, DMG packaging, manual QA template
- [x] Phase 8A: Quick Switcher interaction polish (star-click bug fix, sibling row/star buttons, footer hints, context menu)
- [x] Phase 8B: Accessibility permission stability — live diagnostic snapshot, `tccutil reset` troubleshooting button, local QA install script, accessibility reset script, no cached trust state, stable dev-signing flow
- [x] Phase 8C: Shortcut customization — ShortcutDefinition model, Carbon hotkey re-registration, ShortcutRecorderView, reset to default
- [x] Phase 9: URL and file-reference capture
- [x] Phase 9A: URL and file-reference QA hardening
- [x] Phase 10: Rich text and HTML capture — RTF/HTML read from pasteboard, safe plain-text extraction via FormattedTextExtractor, capture priority extended (RTF beats HTML, both beat plain text URL), 1 MB safety cap, formatted hash includes RTF/HTML data for deduplication, pasteback preserves formatting, saved history stores RTF/HTML data, doc.richtext icon for formatted entries, "Rich Text" / "HTML" subtitles, updated privacy copy
- [x] Phase 10A: Rich text and HTML QA hardening — PasteboardDiagnostics extended with RTF/HTML fields (hasRTF, hasHTML, rtfByteCount, htmlByteCount, plainStringByteCount, firstItemTypeOrder, captureCandidate); FormattedTextExtractor enhanced to strip iframe/object/embed tags; ClipboardCapturePlanner adds browser URL heuristic (minimal HTML/RTF wrappers of plain URLs classified as URL); pasteback fallback verified; saved history hardened for formatted entries; privacy verification for no image/PDF/blob representations; 80 new tests; total 488 tests passing
- [x] Phase 11: Signed alpha distribution hardening — version/build-number management (version-info.sh, CFBundleVersion auto-set from git commit count), release manifest generation (manifest.example.json), signing script post-sign audit (get-task-allow, network entitlements, hardened runtime, signature authority, secure timestamp checks), DMG script hardening (SHA-256 checksum, build-number versioned filename, signed app detection warning), notarization script result checking with log instructions, staple-and-verify trap cleanup and pass/fail summary, end-to-end create-signed-release.sh with credential gating (ALLOW_UNNOTARIZED_ALPHA), verify-release.sh --app/--dmg support with strict mode, DMG verification with trap-mounted app checks, signed alpha QA template (22 test sections), uninstall/reset docs, updated Release/README with credential setup guide, updated ARCHITECTURE.md and TESTING.md
- [x] Phase 11A: Alpha QA execution and release preparation — QA results documented in `QA/Results-Phase-11A-Alpha-0.1.0.md` (20/22 sections PASS, 0 FAIL, signing/notarization BLOCKED), alpha tester instructions in `Release/Alpha-0.1.0-Tester-Instructions.md`, alpha release notes in `Release/Alpha-0.1.0-Release-Notes.md`, no P0/P1 release-blocking bugs found, P2 issues documented, signing/notarization confirmed BLOCKED pending Apple Developer credentials, local release rehearsal passes, README/Release README/ARCHITECTURE/TESTING updated for Phase 11A
- [x] Phase 12: Image/PDF/blob capture design proposal — comprehensive design document (`Docs/Phase-12-Image-PDF-Blob-Design.md`), design review checklist (`Docs/Phase-12-Design-Review-Checklist.md`), updated ARCHITECTURE.md, README.md, and TESTING.md. **Design-only — no runtime implementation.** Recommends file-based blob storage + SwiftData metadata (Option B), images first (Phase 13), PDFs second (Phase 14), arbitrary blobs deferred. No OCR, no image analysis, explicit save only, 10 MB session / 25 MB saved caps.
- [x] Phase 13: Image capture — TIFF, PNG, JPEG pasteboard types. Image session entries memory-only. Thumbnail generation (256px max). Image pasteback with original UTI + TIFF fallback. Explicit-save image persistence via blob files + SwiftData metadata. Blob storage under Application Support/Blobs/. 10 MB session / 25 MB saved caps.
- [x] Phase 13A: Image QA hardening — enhanced diagnostics (image fields in PasteboardDiagnostics), blob edge-case tests, pasteback hardening tests, regression. 47 new tests (588 total).
- [x] Phase 14: PDF capture — com.adobe.pdf and public.pdf pasteboard types. PDFKit thumbnail/page count. Memory-only session PDFs. Blob storage shared with images. 25 MB session/saved caps. Copy/paste-back with com.adobe.pdf + [PDF] fallback.
- [x] Phase 14A: PDF QA hardening — enhanced diagnostics (pdfTypes, pdfByteCountByType, chosenPDFType, pdfWithinSessionCap, firstPDFTypeOrder), blob edge-case tests, pasteback hardening, privacy verification, storage inspector PDF inclusion. 60 new tests (700 total).
- [x] Phase 15: Storage management and blob maintenance — storage dashboard in Preferences, StorageBreakdownSnapshot with counts by kind and size breakdown, BlobIntegrityAuditor for missing/orphan detection, orphan blob cleanup with user confirmation, missing blob handling in Saved History, storage diagnostic report, warning thresholds (250 MB/1 GB), Saved History footer blob info. 52 new tests (752 total). No new capture formats.
- [x] Phase 15A: Storage management QA hardening — path safety hardening (symlink traversal protection in all enumeration loops), comprehensive tests (blob integrity, path safety, warning thresholds, Clear Saved History/Clear All Data, diagnostic report privacy, storage dashboard, regression), manual QA template. 50 new tests (802 total). No new capture formats.
- [x] Phase 16: Alpha polish — product surface audit, menu bar restructured (clear groups, storage status line, Storage Diagnostics item), terminology standardized ("Current Session", "Saved History", "Copy Only", "Automatic Paste"), Quick Switcher/Saved History empty states improved, Preferences deduped (removed duplicate buttons), shortcut note improved, onboarding body text shortened and organized, error messages reviewed, empty states verified, tester packet created, release candidate notes created, QA results created, docs updated. No new capture formats.
- [x] Phase 17: External alpha feedback workflow — feedback intake documents (feedback log, bug report template, triage rules, external alpha test plan, summary), tester packet updated with bug reporting and privacy guidelines, release candidate notes updated with Phase 17 status, README/ARCHITECTURE/TESTING updated. No new runtime features. No external feedback received yet.

## Shortcut Customization

The global shortcut for opening the Quick Switcher can be changed from
**Preferences → General → Open Clipboard History**.

- The default is **\u2318\u21E7V** (Cmd+Shift+V).
- Click the shortcut recorder, press your desired key combination, and the new shortcut is saved automatically.
- **Shortcut recording is local to Preferences** — it does NOT globally intercept keys and does NOT require Input Monitoring or Accessibility.
- The shortcut uses Carbon `RegisterEventHotKey` (the same stable legacy API used for the default). No extra permissions are needed.
- **Shift+V alone is not allowed** because it would block normal typing.
- **Cmd+V, Cmd+Q, Cmd+W, Cmd+Tab, Cmd+Space** are rejected (system conflicts).
- Cmd+Shift+V shows a warning that it may conflict with Paste and Match Style, but is allowed.
- If Carbon registration fails (another app already owns the shortcut), the previous shortcut is kept and an error is shown.
- A "Reset to Default" button restores Cmd+Shift+V.
- The menu bar item updates to show the current shortcut.
- Clear All Data resets the shortcut to default.
- **Accessibility is only required for Automatic Paste, not for the global shortcut.**

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full design document.
See [TESTING.md](TESTING.md) for the manual QA checklist.

## Requirements

- macOS 15 Sequoia or later
- Swift 6 / Xcode 16 toolchain

## Build & Distribution

### Local development (unsigned, always works)

```
swift test
./Scripts/build-app.sh
open .build/ClipboardManagerAllInOne.app
```

### Local QA (stable install path)

```bash
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

### Signed alpha release (requires Apple Developer credentials)

```bash
# Full flow — signs, DMGs, and optionally notarizes
export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"
export NOTARY_PROFILE="your-keychain-profile"  # optional, for notarization
./Scripts/release/create-signed-release.sh

# Without notarization (signed DMG only):
export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"
ALLOW_UNNOTARIZED_ALPHA=1 ./Scripts/release/create-signed-release.sh
```

See [Release/README.md](Release/README.md) for the full signed release flow,
including prerequisites and credential setup.

### Uninstalling

Quit the app. Remove:

- `/Applications/ClipboardManagerAllInOne.app` (or `~/Applications/ClipboardManagerAllInOne.app`)
- `~/Library/Application Support/com.local.clipboard-manager-all-in-one`
- UserDefaults domain: `defaults delete com.local.clipboard-manager-all-in-one`
- Accessibility permission (optional): `tccutil reset Accessibility com.local.clipboard-manager-all-in-one`

No secure deletion is guaranteed. These are standard macOS file/user-defaults removal steps.

### Current Limitations

- **External alpha is in progress** — feedback intake system is prepared, awaiting testers
- Image capture supports TIFF, PNG, and JPEG only (no GIF, HEIC, BMP, or arbitrary blobs)
- PDF capture supports com.adobe.pdf and public.pdf only
- No OCR or image analysis
- No file contents reading
- No webpage metadata fetching (URLs are not fetched — no network requests)
- No external resource loading from HTML
- No auto-update mechanism (no Sparkle)
- No analytics or crash reporting
- No iCloud sync or networking
- Rich text/HTML preview in Quick Switcher is plain text only
- Formatting preservation on paste depends on target app support
- Finder paste-back is best-effort (file references may not paste as files in all apps)
- Naked domains (without http://) remain plain text
- No Mac App Store build
- No sandboxing (the app is not sandboxed — it needs direct pasteboard, Carbon hotkey, and CGEvent access)
- Actual notarization requires Apple Developer credentials — BLOCKED as of Phase 11A
- Signed Gatekeeper verification is BLOCKED pending credentials
- Second Mac / clean user QA is BLOCKED pending additional hardware
- PDF capture supports com.adobe.pdf and public.pdf only — no arbitrary blob or unknown UTI capture
- No PDF text extraction, OCR, or content indexing
- No PDF viewer, page navigation, or embedded resource extraction
- Finder PDF file copies remain file references, not PDF blobs
- PDF pasteback is target-app dependent

### Alpha Tester Resources

- **Tester Packet:** [Release/Alpha-0.4.0-Tester-Packet.md](Release/Alpha-0.4.0-Tester-Packet.md)
- **Release Candidate Notes:** [Release/Alpha-0.4.0-RC-Notes.md](Release/Alpha-0.4.0-RC-Notes.md)
- **Feedback Intake Documents:**
  - Bug Report Template: [QA/External-Alpha-Bug-Report-Template.md](QA/External-Alpha-Bug-Report-Template.md)
  - Triage Rules: [QA/External-Alpha-Triage-Rules.md](QA/External-Alpha-Triage-Rules.md)
  - Test Plan: [QA/External-Alpha-Test-Plan.md](QA/External-Alpha-Test-Plan.md)
  - Feedback Log: [QA/External-Alpha-Feedback-Log.md](QA/External-Alpha-Feedback-Log.md)
  - Summary: [QA/External-Alpha-Summary.md](QA/External-Alpha-Summary.md)
- **QA Results:** [QA/Results-Phase-16-Alpha-Polish.md](QA/Results-Phase-16-Alpha-Polish.md)
- **Tester Instructions (Phase 11A):** [Release/Alpha-0.1.0-Tester-Instructions.md](Release/Alpha-0.1.0-Tester-Instructions.md)
- **Release Notes (Phase 11A):** [Release/Alpha-0.1.0-Release-Notes.md](Release/Alpha-0.1.0-Release-Notes.md)

### External Alpha Status

- **External alpha testing has NOT yet begun.** The feedback intake system is prepared.
- **Ad-hoc/notarization caveat:** The current build is ad-hoc signed only. Notarization is blocked pending Apple Developer ID credentials. Gatekeeper will show an "unidentified developer" warning — right-click > Open to bypass.
- **Do not send private clipboard contents in bug reports.** See the [Bug Report Template](QA/External-Alpha-Bug-Report-Template.md) for privacy guidelines.
- Testers should describe copied content generically (e.g. "plain text from TextEdit") without including the actual copied text, URLs, filenames, or image/PDF data in bug reports.
