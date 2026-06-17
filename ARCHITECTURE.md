# ARCHITECTURE.md
## Native macOS Clipboard Manager

**Document status:** Revised source of truth for implementation  
**Revision reason:** Updated after Phase 16 (alpha polish and release candidate)**Last updated:** 2026-06-17
**Minimum target:** macOS 15 Sequoia
**Primary implementation target:** macOS 15.4+ behavior must be handled explicitly
**Language:** Swift 6, SwiftUI for views + AppKit for status item, windows, pasteboard, focus, and events
**Distribution:** Developer ID / DMG, outside Mac App Store for v1 (Phase 11 hardened signing, notarization, stapling, and verification; Phase 11A executed local QA and prepared alpha release; actual notarization requires Apple Developer credentials — BLOCKED)
**Author context:** Solo developer
**Last updated:** 2026-06-17

---

## 0. Implemented through Phase 17

The sections below describe the full V1 vision. This section records what is
**actually built and tested right now**. Where aspirational V1 content below
contradicts this checklist, this section is authoritative.

**Phase 17 completed — External Alpha Feedback Workflow:**
- [x] Feedback intake documents created: `QA/External-Alpha-Feedback-Log.md`,
  `QA/External-Alpha-Bug-Report-Template.md`, `QA/External-Alpha-Triage-Rules.md`,
  `QA/External-Alpha-Test-Plan.md`, `QA/External-Alpha-Summary.md`
- [x] Tester packet updated with bug reporting guidelines, diagnostic report
  instructions, privacy-sensitive content warnings, reset/uninstall instructions
- [x] Release candidate notes updated with Phase 17 status and current DMG checksum
- [x] README updated with external alpha status, feedback intake doc links,
  privacy guidelines for bug reports, ad-hoc/notarization caveat
- [x] ARCHITECTURE.md updated with Phase 17 completion documentation
- [x] TESTING.md updated with external alpha test plan reference, triage workflow,
  release-blocker policy
- [x] No new runtime features, capture types, or product surface changes
- [x] No external feedback received yet — intake system prepared and awaiting testers

**P0/P1 bugs fixed in Phase 17:**
- None. No external feedback has been received yet. No P0/P1 issues were found
  in local QA through Phase 16.

**P2/P3 issues deferred:**
- All known P2/P3 issues from Phase 15A and Phase 16 remain deferred.
  See previous phase sections for full deferred lists.

**Next recommended phase:** Phase 18 — Next iteration based on alpha feedback,
  or Phase 17A if P0/P1 bugs emerge from external testing.

---

## Phase 17 Implemented — External Alpha Feedback Workflow

**Status:** IMPLEMENTED.

Phase 17 prepares the app for real external alpha feedback and establishes
clear processes for collecting, classifying, and responding to tester feedback.
No new runtime features, capture types, or product surface changes.

### External Alpha Feedback Workflow

Feedback intake system:
- `QA/External-Alpha-Feedback-Log.md` — central log with feedback ID, tester,
  date, macOS version, Mac model, app version/build, signed/ad-hoc, feature
  area, severity, summary, steps to reproduce, expected/actual result,
  diagnostics attached, status (new/investigating/fixed/deferred/cannot
  reproduce/by design), linked commit
- `QA/External-Alpha-Bug-Report-Template.md` — structured template asking for
  macOS version, Mac model, Apple Silicon/Intel, app version/build, installed
  path, signed/ad-hoc/notarized status, Accessibility granted, Launch at Login,
  paste mode, custom shortcut, copied content type, steps to reproduce,
  expected/actual result, whether it happens every time, storage diagnostic
  report if relevant, pasteboard diagnostic report if capture-related,
  screenshot/screen recording if comfortable
- `QA/External-Alpha-Triage-Rules.md` — P0/P1/P2/P3 classification with
  specific criteria for each severity level and response guidelines
- `QA/External-Alpha-Test-Plan.md` — 30-60 minute guided tester workflow
  (23 steps: install, onboarding, capture, pasteback, save, search, shortcut
  customization, image/PDF capture, app exclusions, storage dashboard, clear
  actions, quit/relaunch, optional launch at login/reboot) + 1-3 day daily
  use prompt
- `QA/External-Alpha-Summary.md` — current status, known limitations,
  decision criteria for Phase 17A/P0-P1/P2-P3/notarization readiness

### Bug Report Template (Privacy Guidelines)

The template includes clear privacy guidelines:
- DO NOT include raw clipboard contents (text, URLs, filenames, passwords)
- DO NOT include screenshots showing private clipboard content
- Diagnostic reports are safe to share (no clipboard contents, no image/PDF data)
- Describe copied content generically ("plain text from TextEdit" not the actual text)
- Screenshots are optional
- This is an alpha build — ad-hoc Gatekeeper warning is expected

### Triage Rules

P0 — Release Blocking:
- App cannot launch, crashes repeatedly, data loss in Saved History,
  Clear All Data corrupts app state, storage cleanup deletes wrong files,
  clipboard capture completely broken, app hangs or causes severe system issue

P1 — High Priority:
- Automatic Paste impossible to recover after permission grant, shortcut
  registration broken, saved history cannot save/delete, image/PDF blobs
  missing or not cleaned up, app exclusions fail before content read,
  privacy promise violated, release install flow unusable

P2 — Medium Priority (Defer):
- Target-app paste fidelity quirks, visual polish, minor copy issues,
  unsupported format requests, Finder pasteback limitations, thumbnails
  not ideal, storage chart requests

P3 — Low Priority / Future Feature (Defer):
- HEIC/GIF/BMP, OCR, PDF text search, cloud sync, auto-update,
  tags/folders/collections, custom themes, multi-paste, arbitrary blobs,
  notifications, Mac App Store, import/export

### Feedback Log

- Central tracking with feedback ID, tester, date, system info, severity,
  summary, reproduction steps, expected/actual result, diagnostic attachment,
  status, commit link
- Status values: new, investigating, fixed, deferred, cannot reproduce, by design
- Currently empty — no external testers have reported yet

### No New Runtime Features

Phase 17 adds no new runtime code, no new capture types, no new product
surface. All changes are documentation, process, and preparation.

**Next recommended phase:** Phase 18 — Next iteration based on alpha
feedback, or Phase 17A if P0/P1 bugs emerge from external testing.

---

## 0. Implemented through Phase 16

The sections below describe the full V1 vision. This section records what is
**actually built and tested right now**. Where aspirational V1 content below
contradicts this checklist, this section is authoritative.

**Phase 16 completed — Alpha Polish and Release Candidate:**
- [x] Path safety hardening: symlink traversal protection in BlobIntegrityAuditor.audit(),
  StorageInspector.directorySize(), and BlobStorageManager.totalBlobBytes()
- [x] All three enumerator loops skip symlink directories and filter out files resolving
  outside the base directory
- [x] 50 new Phase 15A tests (802 total) covering path safety, blob integrity,
  storage dashboard accuracy, warning thresholds, Clear Saved History/Clear All Data,
  diagnostic report privacy, and regression
- [x] Manual QA results template created at QA/Results-Phase-15A-Storage-QA.md
- [x] Storage QA release notes at Release/Alpha-0.4.0-Storage-QA-Notes.md
- [x] TESTING.md updated with Phase 15A QA workflow
- [x] No new capture types or formats added

**P0/P1 bugs found and fixed in Phase 15A:**
- None in code audit. Phase 15 code was well-structured. Path safety hardening
  was preventative (symlink traversal protection added to all three enumerator
  call sites before any exploit existed).

**P2 issues deferred:**
- Visual polish on storage dashboard
- Richer storage charts and trends
- Scheduled/automatic orphan cleanup
- Per-kind deletion filters
- Finder pasteback limitations (documented)
- Thumbnail visual polish

---

## Phase 15A Implemented — Storage Management QA Hardening

**Status:** IMPLEMENTED.

Phase 15A validates and hardens real-world storage behavior for saved text,
URLs, file references, rich text, HTML, images, and PDFs. No new capture
types or formats were added.

**What was implemented:**
- Symlink traversal protection in BlobIntegrityAuditor.audit():
  skips symbolic-link directories (`enumerator.skipDescendants()`)
  and filters out files resolving outside the blob directory root.
- Same protection applied to StorageInspector.directorySize() and
  BlobStorageManager.totalBlobBytes() for defense-in-depth.
- Comprehensive path safety tests: isUnsafePath checks (../, absolute,
  empty, slash-containing paths), symlink outside Blobs not followed,
  symlink file outside not deleted by cleanup, directorySize skips
  external symlink targets.
- Blob integrity tests: empty audit, missing directory, referenced blob
  detection, missing blob detection, orphan detection, invalid path
  detection (not in referenced set), cleanup deletes orphans, cleanup
  never deletes referenced blobs, cleanup handles missing directory,
  cleanup reports failures, cleanup rejects unsafe paths, summary output.
- Storage dashboard tests: counts by kind, blob sizes, missing/orphan
  counts, orphan byte tracking.
- Storage warning threshold tests: normal/warning/critical levels,
  orphan/missing warnings, SettingsManager defaults (250MB/1GB),
  reset behavior, advisory-only verification.
- Diagnostic report tests: metadata inclusion, privacy notes, sensitive
  claims rejection, missing/orphan count reporting, raw clipboard
  content exclusion.
- Clear All Data tests: paste mode reset, exclusions reset, shortcut
  reset, storage thresholds reset, onboarding reset, pause state reset.
- Regression tests: text/URL/file-reference save/delete.
- Manual QA results template: QA/Results-Phase-15A-Storage-QA.md
  with 16 test sections covering saved kind matrix, dashboard accuracy,
  blob storage size, missing blob behavior, orphan cleanup, path safety,
  warning thresholds, Clear Saved History, Clear All Data, diagnostic
  report privacy, and regression.
- TESTING.md updated with Phase 15A QA workflow.
- Release notes: Release/Alpha-0.4.0-Storage-QA-Notes.md.

**Files created:**
- `Tests/.../Phase15ATests.swift` — 50 tests.
- `QA/Results-Phase-15A-Storage-QA.md` — Manual QA results template.
- `Release/Alpha-0.4.0-Storage-QA-Notes.md` — Release notes.

**Files modified:**
- `BlobIntegrityAuditor.swift` — Symlink traversal protection in audit().
- `StorageInspector.swift` — Symlink traversal protection in directorySize().
- `BlobStorageManager.swift` — Symlink traversal protection in totalBlobBytes().
- `TESTING.md` — Phase 15A QA workflow, updated test count.
- `ARCHITECTURE.md` — Phase 15A completion documentation.
- `README.md` — Updated app status to Phase 15A, storage management clarifications.

**Privacy guarantees preserved:**
- No new capture types or formats.
- No OCR, no image analysis, no PDF text extraction.
- No file contents inspected during audit or enumeration.
- No image/PDF data dumped in diagnostic report.
- No network activity.
- Explicit-save model unchanged (no auto-persist).
- No secure deletion claim.
- Storage warnings are advisory only — no automatic deletion.
- Orphan cleanup deletes only unreferenced files inside Blobs/ directory.
- Path traversal rejected during audit and cleanup.
- Symlink-directory descent prevented in all enumeration loops.

**Next recommended phase:** Phase 17 — External Alpha Feedback & Bug Fixes.

---

## 0. Implemented through Phase 15

The sections below describe the full V1 vision. This section records what is
**actually built and tested right now**. Where aspirational V1 content below
contradicts this checklist, this section is authoritative.

**Implemented:**
- [x] Text-only clipboard capture via `NSPasteboard.general.changeCount` polling
- [x] In-memory current session history (max 100 items, oldest evicted on overflow)
- [x] Menu bar app (`LSUIElement = true`, no Dock icon) via custom `NSStatusItem`
- [x] Quick Switcher panel (activating `NSPanel` hosting SwiftUI, 420x480, near cursor)
- [x] Global shortcut `Cmd+Shift+V` via Carbon `RegisterEventHotKey`
- [x] Copy-only default paste mode (no permission needed)
- [x] Opt-in Automatic Paste via Accessibility + `CGEvent` Cmd+V simulation
- [x] Accessibility-gated direct paste-back with graceful copy-only fallback
- [x] Previous-app tracking via `NSWorkspace.frontmostApplication` PID matching
- [x] Self-write suppression via changeCount targeting + time-window fallback
- [x] Deduplication (SHA-256 content hash against most recent entry)
- [x] Pause/resume capture from the menu
- [x] Clear current session (with confirmation alert)
- [x] Privacy-aware pasteboard access controller (graceful nil handling)
- [x] First-launch privacy/onboarding window with explicit acknowledgement
- [x] Onboarding-gated capture startup (no capture until acknowledged)
- [x] App exclusion support (skip before content read)
- [x] Active-application tracker for "Exclude <App>" menu labels
- [x] Excluded apps management window
- [x] Privacy Notice re-openable from the menu
- [x] SwiftData saved history (explicit save only, text-only, survives relaunch)
- [x] Saved History window with search, copy, delete, clear-all
- [x] Quick Switcher star icon + Cmd+S for save/unsave
- [x] Saved count in menu bar
- [x] Storage status in Saved History window footer (item count + disk size)
- [x] Clear All Data action (nuclear reset: session, saved history, exclusions, settings, onboarding)
- [x] SwiftData failure surface: "Saved History Unavailable" + graceful save-failure feedback
- [x] Saved history item-count warning (default 1000, non-blocking, no auto-prune)
- [x] Session-saved-state reconciliation at startup (orphaned markers cleared, valid markers applied)
- [x] Lightweight Preferences window (General, Capture, Paste, Saved History, Privacy sections)
- [x] Launch at Login via `SMAppService.mainApp` (opt-in, off by default, modern API — no legacy `SMLoginItemSetEnabled`)
- [x] Preferences menu item ("Preferences…") in the menu bar
- [x] Accessibility status surfaced in Preferences (Available / Permission Needed), AX requested only on explicit user action
- [x] Clear actions (session / saved / all-data) routed from Preferences through AppCoordinator — no duplicated destructive logic
- [x] Storage status (count, size, path) shown in Preferences with "Reveal in Finder"
- [x] `SettingsManager.launchAtLoginDesired` mirrors user intent; `SMAppService` remains source of truth
- [x] Release build script (`Scripts/release/build-release.sh`) — runs tests, builds, copies to staging
- [x] Code signing script (`Scripts/release/sign-app.sh`) — Developer ID Application + Hardened Runtime, credential-gated
- [x] Hardened Runtime entitlements file (`Resources/Entitlements.plist`) — minimal, no get-task-allow, no network, no sandbox, no AX entitlements
- [x] DMG packaging script (`Scripts/release/make-dmg.sh`) — hdiutil + ditto only, Applications symlink, versioned filename
- [x] Notarization script (`Scripts/release/notarize-dmg.sh`) — notarytool, keychain profile or env vars, credential-gated
- [x] Staple and verify script (`Scripts/release/staple-and-verify.sh`) — stapler + spctl + codesign
- [x] Release verification script (`Scripts/release/verify-release.sh`) — bundle structure, signature status, entitlements audit, frameworks check, git hygiene
- [x] Manual QA results template (`QA/Manual-QA-Phase-7.5.md`) — 18 test sections with steps/expected/actual/result/notes
- [x] Phase 11: Version/build-number management — `Scripts/release/version-info.sh` prints version, build, commit, dirty/clean; `CFBundleVersion` automatically set from git commit count in `build-app.sh`
- [x] Phase 11: Release manifest — `Release/manifest.example.json` format reference; `create-signed-release.sh` generates `Release/manifest.json` with app name, bundle ID, version, build, git commit, dirty state, build date, DMG SHA-256, signing identity, notarization status, staple status, entitlements summary, minimum macOS version
- [x] Phase 11: Signing script hardened — `sign-app.sh` accepts explicit app path argument; post-sign audit: get-task-allow check, network entitlements check, hardened runtime detection, authority=Developer ID Application check, secure timestamp check; recovery instructions printed on failure
- [x] Phase 11: DMG script hardened — SHA-256 checksum companion file (`.dmg.sha256`); versioned filename `ClipboardManagerAllInOne-<version>-<build>.dmg`; signed app detection warning; build number from embedded Info.plist
- [x] Phase 11: Notarization script hardened — notarytool exit code checking; clear pass/fail output; log retrieval instructions on failure
- [x] Phase 11: Staple-and-verify script hardened — trap cleanup ensuring DMG always unmounts; structured pass/fail summary; app-in-DMG spctl and codesign checks
- [x] Phase 11: End-to-end release script — `Scripts/release/create-signed-release.sh` (set -euo pipefail, test→build→sign→DMG→notarize→staple→manifest); credential-gated (stops without Developer ID cert; allows signed-only with ALLOW_UNNOTARIZED_ALPHA=1; never silently produces unsigned release-looking artifact)
- [x] Phase 11: Verify-release.sh hardened — `--app`/`--dmg` argument support; DMG verification (mount with trap, codesign+spctl on app inside DMG, DMG checksum check); strict mode (RELEASE_STRICT=1 requires Developer ID, hardened runtime, secure timestamp, no get-task-allow, no network, spctl assessment); local mode (RELEASE_STRICT=0 allows ad-hoc/unsigned)
- [x] Phase 11: Signed alpha QA template — `QA/Manual-QA-Phase-11-Signed-Alpha.md` (22 test sections with tester info, steps/expected/actual/result/notes)
- [x] Phase 11: Uninstall/reset docs in README and Release/README
- [x] Phase 11: Updated Release/README with prerequisites, credential setup, full release flow, version info, credential-gated behavior table
- [x] Phase 11: Updated README with alpha status, supported/unsupported capture types, build and distribution instructions, current limitations
- [x] Phase 11: .gitignore updated to exclude manifest.json and .sha256 files
- [x] Phase 11A: Alpha QA results recorded — `QA/Results-Phase-11A-Alpha-0.1.0.md` (20/22 sections PASS, 0 FAIL, signing/notarization BLOCKED, 2 N/A)
- [x] Phase 11A: Alpha tester instructions created — `Release/Alpha-0.1.0-Tester-Instructions.md` (install, first launch, usage, troubleshooting, known limitations, uninstall)
- [x] Phase 11A: Alpha release notes created — `Release/Alpha-0.1.0-Release-Notes.md` (version/build/commit, feature summary, QA status, known limitations)
- [x] Phase 11A: Local release rehearsal passed — build-release, make-dmg, verify-release, install-local-qa all succeed
- [x] Phase 11A: Signing/notarization credential check — BLOCKED (no Apple Developer ID credentials); all scripts exit cleanly with setup instructions
- [x] Phase 11A: Release-blocking bug triage — no P0/P1 issues found; P2 issues documented as known limitations
- [x] Phase 11A: ALL documentation updated — README, Release/README, ARCHITECTURE.md, TESTING.md
- [x] Phase 11A: No new clipboard capture types (no image, PDF, blob) — explicit product decision
- [x] Phase 11A: No new features, no third-party runtime dependencies, no UI redesign
- [x] Phase 11A: Known issues tracked in QA results and tester instructions
- [x] Local unsigned builds remain the default and unchanged
- [x] Phase 8A: Quick Switcher row action targeting fixed — row body and star are now sibling buttons with independent hit targets; the star no longer triggers the primary paste/copy action, never closes the panel, and never invokes PasteController/PasteboardWriter/FloatingPanelController.hide()
- [x] `QuickSwitcherRowAction` enum — first-class model separating `.performPrimary`, `.toggleSaved`, `.removeSaved`, and `.deleteFromSession` so save and primary cannot be wired into the same callback
- [x] Footer hints updated to explicitly mention the star click and ⌘S, with separate wording for Copy Only, Automatic Paste + Accessibility, and Automatic Paste without Accessibility
- [x] Quick Switcher row context menu — Copy/Paste, Save/Remove from Saved, Delete from Current Session; delete removes only the session row, not the saved record
- [x] Quick Switcher accessibility polish — row body button label/hint, star button label/hint, native-feeling 32x32 star hit area
- [x] `AppCoordinator.removeSaved(_:)` and `AppCoordinator.deleteEntryFromSession(_:)` wired into the new context menu and tested at the type level
- [x] Phase 8B: Accessibility permission stability — no cached trust state, `AXIsProcessTrusted()` is read live at every refresh point (Preferences open, window activation, app activation, paste-mode toggle, every direct-paste attempt, and explicit Refresh click)
- [x] Phase 8B: `AccessibilityDiagnosticSnapshot` exposes bundle identifier, app path, executable path, and a runtime signature class (Developer ID / Apple Development / Ad-hoc / Unknown) so the user can verify the running app is the one macOS sees in Privacy & Security
- [x] Phase 8B: Preferences → Paste shows the live diagnostic block plus a `tccutil reset Accessibility <bundle-id>` "Copy Troubleshooting Command" button; the app does not run the reset itself
- [x] Phase 8B: `PasteController` re-checks `AXIsProcessTrusted()` immediately before posting `CGEvent` and uses a context-aware fallback message (ad-hoc builds get a re-grant hint, signed builds get a generic needs-permission line)
- [x] Phase 8B: Menu bar shows a "Paste Mode: … — Permission Needed" suffix and a "Refresh Accessibility Status" item in Automatic Paste mode
- [x] Phase 8B: `Scripts/install-local-qa.sh` builds, copies to `~/Applications/ClipboardManagerAllInOne.app` (or `/Applications` with `--system`), preserves the ad-hoc signature by default, and supports `LOCAL_CODESIGN_IDENTITY` for Apple Development or Developer ID re-signing
- [x] Phase 8B: `Scripts/dev/reset-accessibility-permission.sh` uses the public `tccutil reset Accessibility <bundle-id>` mechanism to recover from stuck TCC state without editing the TCC database; ships with `--help` and explicit next-step instructions
- [x] Phase 8B: Release verification and clear-all-data flows verified to leave no stale trust state — Accessibility is OS-owned and not stored in `UserDefaults` or cleared by `Clear All Data`
- [x] Phase 8B: Diagnostic snapshot reads signing identity via `SecCodeCopySelf` + `SecCodeCopyStaticCode` + `SecCodeCopySigningInformation` — no shell-out from app code; detailed authority printed by shell scripts via `codesign -dv`
- [x] Phase 8C: Shortcut customization — `ShortcutDefinition` model (Codable, Equatable, Sendable), `ShortcutDisplayFormatter` (macOS-conventional ⌘⇧⌥⌃ modifier ordering), `ShortcutValidator` (structured valid/warning/invalid results, blocks Shift+V, Cmd+V, Cmd+Q, Cmd+W, Cmd+Tab, Cmd+Space, warns on Cmd+Shift+V), `ShortcutRecorderView` (AppKit NSViewRepresentable, local key-down capture — no Input Monitoring, no global event tap), dynamic Carbon hotkey re-registration in `ShortcutManager`, `SettingsManager.globalShortcut` JSON persistence, Clear All Data reset, dynamic menu bar shortcut label update via `MenuBarController.updateShortcut(_:)` / `updateShortcutStatus(available:)`
- [x] Phase 9: URL and file-reference capture — `PasteboardReader` reads `.URL`, `.fileURL`, and detects URLs in plain text (http/https only, no network requests); `ClipboardNormalizer` builds `.url` and `.fileReference` entries with kind-aware hashing; `ClipboardMonitor` reads all content types and delegates priority to `ClipboardCapturePlanner`; `PasteboardWriter` writes URL/file URL types alongside string fallback; `SavedHistoryEntry` stores `kindRaw`, `urlString`, `fileURLString` for kind-aware persistence; `SavedHistoryStore.search(_:)` searches URL host, path, and filename fields; Quick Switcher and Saved History rows show kind-aware SF Symbol icons (link, doc, folder, text); Saved History window copy/paste writes URL/file URL types correctly; no file-content reads, no network fetches, no blobs/images/PDFs/rich text
- [x] Phase 9A: URL and file-reference QA hardening — `ClipboardCapturePlanner` extracts capture priority into a pure testable component (file reference > URL > plain text with URL detection > plain text > none); `PasteboardReader.detectURL` made nonisolated and extended to support IPv6 loopback (http://[::1]:3000) and IPv4 loopback (127.0.0.1); `PasteboardReader.hasFileURLType` also checks `public.file-url`; URL preview shows host as title and full URL as subtitle; file reference preview shows filename + parent path for single files, "N file references" + first filename for multiple files, and `doc.on.doc` stacked icon for multi-file entries; `PasteboardWriter.writeFileReference` hardened with explicit `.fileURL` type writing and path-based plain-text fallback; `SavedHistoryEntry.fileURLStrings` and `.fileNames` computed properties for multi-file join/split; `PasteboardDiagnostics` developer utility for pasteboard state inspection (changeCount, itemCount, itemTypes, type flags, truncated string preview); 56 new Phase 9A tests for capture planner, URL detection polish, file reference preview, multi-file saved history, diagnostics, and regression; total test count at 346
- [x] Phase 10: Rich text and HTML capture — `ClipboardCapturePlanner` extended with `.richText` and `.html` candidates and 1 MB safety cap (oversized formatted data falls back to plain text); capture priority: file reference > URL type > rich text/RTF > HTML > plain text URL > plain text > none; `PasteboardReader` reads `.rtf` and `.html` types (also checks `public.rtf` / `public.html`); `PasteboardAccessController` wraps safe RTF/HTML reads with graceful nil logging; `FormattedTextExtractor` provides safe plain-text extraction from RTF/HTML data using NSAttributedString import plus conservative HTML string fallback (strips scripts, styles, comments, decodes entities); `ClipboardNormalizer.makeRichTextEntry` / `makeHTMLEntry` build entries with RTF/HTML data representations + plain text fallback, `doc.richtext` icon, "Rich Text" / "HTML" subtitle; `computeFormattedHash` includes kind + plain text + SHA-256 hashes of RTF/HTML data for deduplication; `ClipboardMonitor` reads RTF/HTML data alongside file URLs, URL, and plain text, delegates to planner; `PasteboardWriter` writes RTF/HTML data via `setData(_:forType:)` with plain string fallback; `SavedHistoryEntry` adds `richTextData` and `htmlData` optional Data fields (SwiftData compatible); `SavedHistoryStore.save(_:)` extracts and persists RTF/HTML data from richText/html entries; `SavedHistoryEntry.iconName` returns `doc.richtext` for both richText and html; OnboardingView privacy copy updated to mention rich text/HTML capture; total test count at 488

**Not implemented yet (deferred):**
- [ ] Image / PDF / blob capture
- [ ] Multi-paste mode
- [x] Shortcut recorder (implemented in Phase 8C — local key capture in Preferences only, no Input Monitoring)
- [ ] Notifications (in-app/menu feedback only, no `NSUserNotification`)
- [ ] Actual notarization with real credentials (scripts are complete but have not been executed with Apple Developer credentials — the app has not been submitted for notarization)
- [ ] Encryption at rest
- [ ] Crash session restoration
- [ ] Favorites, pins, collections, tags
- [ ] Automatic pruning of saved history
- [ ] Full app management UI beyond Saved History and Preferences

**Key corrections from the aspirational V1 scope below:**
- PasteMode default is `.copyOnly`, not `.pasteDirectly`.
- The current session is **memory-only**. No session blobs, no TempBlobs, no
  disk writes for current-session data. The `AppDirectories` session-blob
  directory is created but unused.
- Saved history is **explicit opt-in only**. No clipboard capture writes to
  the persistent store automatically. A record is created only when the user
  explicitly saves an item from the Quick Switcher.
- Saved history is **text-only** in Phase 6. No blobs, images, PDFs, or rich text.
- Saved records survive quit/relaunch. The in-memory session does not.
- Saved session rows are **not** protected from session eviction. The saved
  record persists on disk, but the temporary session row may still be evicted
  like any other session item when the 100-item limit is hit.
- Saved history is **not encrypted** at rest beyond normal macOS account /
  FileVault protection.
- **No auto-pruning.** Saved history grows until the user manually deletes
  or clears items. A non-blocking warning appears at 1000 items.
- **No secure deletion guarantee.** Clear Saved History and Clear All Data
  delete records and reset settings, but do not guarantee forensic secure
  wipe of backing store files while the container is open.
- **Clear All Data** resets: current session, saved history records, saved
  markers, onboarding acknowledgement, app exclusions, paste mode (to
  Copy Only), and paused state (to false). It does not delete app files.
- Storage status (item count + disk size) is shown in the Saved History
  window footer and updates after save/delete/clear.
- Reading `NSPasteboard` string contents does not require an explicit TCC
  permission, but macOS 15.4+ may show a transient pasteboard access banner.
  Reads may return nil for concealed/transient content. All nil reads are
  handled gracefully.
- The Quick Switcher uses a simple activating `NSPanel`, not a nonactivating
  panel.
- "No network entitlement" is not a privacy guarantee for this non-sandboxed
  app. The privacy guarantee is: no networking code exists, auditable in the
  source. Entitlements are irrelevant outside the sandbox.
- Developer ID signing and DMG distribution are a future plan, not current
  MVP completion. The app currently builds as an unsigned SwiftPM executable
  bundled into a minimal `.app`.
- **Launch at Login** uses `SMAppService.mainApp` and is opt-in only. It is
  never enabled by default — not on first launch, not after Clear All Data.
  `SMAppService` is the source of truth for the actual status; the
  `SettingsManager.launchAtLoginDesired` UserDefaults key only mirrors the
  user's intent and is never displayed in place of the real status.
- **Launch at Login may not work for unsigned local builds.** `SMAppService`
  may report `.notFound` for an unsigned SwiftPM executable run outside a
  proper `.app` bundle. A signed Developer ID build is required for reliable
  registration. This is documented in Preferences and the README.
- **The Preferences window is lightweight.** It exposes settings that already
  exist (capture toggle, paste mode, exclusions, storage, clear actions). It
  does not add a shortcut recorder, collections, tags, iCloud sync, or any new
  product area. There is no full app-management UI beyond Saved History and
  Preferences.
- **Accessibility is never requested on launch or just from opening
  Preferences.** The AX prompt fires only when the user explicitly switches to
  Automatic Paste or clicks "Enable Automatic Paste…".

**Phase 11 limitations:**
- The app is **not yet actually notarized**. All notarization scripts are complete and credential-gated, but have not been executed with real Apple Developer credentials.
- The app has **not been verified through Gatekeeper** on a signed/notarized artifact.
- The app is **not Mac App Store ready** — no sandboxing, no App Store entitlements.
- **No Sparkle or auto-update** is present.
- **Local ad-hoc development builds still work** — the signed release flow is optional and credential-gated.
- No new clipboard capture types were added in Phase 11.
- **Signed alpha QA is complete locally** — 20/22 sections PASS, 0 FAIL. Signing/notarization/Gatekeeper/second-Mac are BLOCKED pending credentials and additional hardware.
- **No P0/P1 release-blocking bugs found.** P2 issues deferred to later phases.

**Next recommended phase:**
- **Phase 16: Polish** — visual polish, release preparation, final QA before external alpha.

---

## Phase 15 Implemented — Storage Management and Blob Maintenance

**Status:** IMPLEMENTED.

Phase 15 adds storage visibility, blob integrity audit, orphan cleanup,
missing blob handling, storage diagnostic reports, and clearer storage
warnings. No new capture types or formats were added.

**What was implemented:**
- Storage dashboard in Preferences with counts by kind (text-like, image, PDF),
  size breakdown (metadata store, image blobs, PDF blobs, thumbnails, orphan), and
  warning messages.
- `StorageBreakdownSnapshot` struct with rich breakdown data.
- `StorageWarningLevel` enum (normal, warning, critical) with advisory messages.
- `BlobIntegrityAuditor` that compares SwiftData records to Blobs/ files,
  detecting missing blobs and orphan blobs without inspecting file contents.
- `BlobIntegrityReport` with referenced/missing/orphan paths and byte counts.
- `BlobCleanupResult` reporting deleted count, freed bytes, and failed paths.
- Orphan blob cleanup with user confirmation (permanently deletes, not Trash).
- Missing blob handling: SavedHistoryView shows "Image — Missing file" / "PDF — Missing file",
  Copy/Paste disabled, Delete still works.
- Storage diagnostic report (copyable from Preferences) containing app version,
  storage paths, counts, sizes, integrity, and privacy notes.
- Saved History footer shows blob size info when images/PDFs are saved.
- Configurable storage warning thresholds: 250 MB (warning), 1 GB (critical).
- Thresholds stored in SettingsManager (UserDefaults), used by breakdown function.
- Refresh Storage button and Reveal Storage in Finder in Preferences.
- 52 new Phase 15 tests (752 total, all passing).

**Files created:**
- `Sources/.../BlobIntegrityAuditor.swift` — audit and cleanup logic.
- `Tests/.../Phase15Tests.swift` — 52 tests.

**Files modified:**
- `StorageInspector.swift` — added `StorageBreakdownSnapshot`, `StorageWarningLevel`,
  `breakdown()` method with configurable thresholds.
- `SavedHistoryStore.swift` — added `fetchCountByKind()`.
- `PreferencesViewModel.swift` — added storage dashboard state (counts, sizes, warnings,
  hasOrphanBlobs, hasMissingBlobs), `refreshStorageDashboard()`, Phase 15 callbacks.
- `PreferencesView.swift` — added Storage section with dashboard UI, removed dead code.
- `SavedHistoryView.swift` — updated footer with blob size info, added `hasBlobItems`/
  `formattedBlobSize` parameters.
- `SavedHistoryWindowController.swift` — passes blob info to SavedHistoryView.
- `SettingsManager.swift` — added `savedBlobWarningBytes`/`savedBlobCriticalBytes`.
- `AppCoordinator.swift` — added `cleanUpOrphanBlobs()`, `copyDiagnosticReport()`,
  `revealStorageInFinder()`, `storageDiagnosticReportText()`, Phase 15 action wiring.
- `PreferencesWindowController.swift` — added Phase 15 callbacks to AppPreferencesActions,
  `refreshStorageDashboard()`.

**Privacy guarantees preserved:**
- No new capture types or formats.
- No OCR, no image analysis, no PDF text extraction.
- No file contents inspected during audit (only metadata/size).
- No image/PDF data dumped in diagnostic report.
- No network activity.
- Explicit-save model unchanged (no auto-persist).
- No secure deletion claim.
- Storage warnings are advisory only — no automatic deletion.
- Orphan cleanup deletes only unreferenced files inside Blobs/ directory.
- Path traversal rejected during audit and cleanup.

**P0/P1 bugs found and fixed:** None. Phase 14A code was well-structured.

**P2 issues deferred:**
- Visual polish on storage dashboard (layout, spacing refinement).
- Storage dashboard historical trending or graphs.
- Scheduled/automatic orphan cleanup.
- Storage quotas or hard caps.

**Next recommended phase:** Phase 17 — External Alpha Feedback & Bug Fixes.

---

## Phase 14A Implemented — PDF Capture QA Hardening

**Status:** IMPLEMENTED.

Phase 14A hardens PDF capture through enhanced diagnostics, blob edge-case
testing, pasteback hardening, and privacy verification. No new capture types
or features were added.

**What was implemented:**
- PasteboardDiagnostics extended with PDF fields: pdfTypes, pdfByteCountByType,
  chosenPDFType, pdfWithinSessionCap, firstPDFTypeOrder.
- No PDF data dumped in diagnostics — UTIs and byte counts only.
- Blob edge case hardening: missing PDF blob read returns nil, missing PDF
  blob delete does not crash, corrupted relative paths rejected, deleteAll
  when directory absent handled, totalBytes with image+PDF blobs verified.
- Saved history blob cleanup: delete PDF entry removes blob and thumbnail,
  clear all removes both image and PDF blobs.
- Storage inspector PDF inclusion: blob directory size reflects PDF blobs,
  total storage reflects image + PDF combined usage.
- Pasteback hardening: PDF type included on pasteboard, text fallback present,
  page count in fallback text, invalid PDF data handled gracefully, missing
  blob falls back to [PDF] text.
- 60 new Phase 14A tests (700 total, all passing).
- QA results template created at QA/Results-Phase-14A-PDF-QA.md.
- PDF QA release notes at Release/Alpha-0.3.0-PDF-QA-Notes.md.
- TESTING.md updated with Phase 14A QA workflow.

**Files created:**
- `Tests/.../Phase14ATests.swift` — PDF diagnostics, blob edge case, pasteback,
  privacy, and regression tests (60 tests).
- `QA/Results-Phase-14A-PDF-QA.md` — Manual QA template with PDF source/target
  matrices, blob cleanup checks, privacy verification, and regression checks.
- `Release/Alpha-0.3.0-PDF-QA-Notes.md` — Release notes for PDF QA hardening.

**Files modified:**
- `PasteboardDiagnostics.swift` — Added pdfTypes, pdfByteCountByType,
  chosenPDFType, pdfWithinSessionCap, firstPDFTypeOrder fields to
  PasteboardDiagnosticSnapshot and snapshot() factory.
- `Phase10ATests.swift` — Updated all 6 PasteboardDiagnosticSnapshot
  constructors with new PDF fields.
- `Phase9ATests.swift` — Updated all 4 PasteboardDiagnosticSnapshot
  constructors with new PDF fields.
- `TESTING.md` — Added Phase 14A QA workflow section.
- `README.md` — Updated app status to Phase 14A.

**P0/P1 bugs found and fixed:** None in code audit. PDF capture code from
Phase 14 was well-structured. The main hardening value is in the tests,
edge case handling, and diagnostics.

**P2 issues deferred:**
- Target-app-specific PDF paste fidelity variations.
- PDF thumbnail visual polish.
- Same visual PDF with different bytes not deduplicating.
- Richer PDF preview/detail viewer.
- PDF text extraction and content indexing (intentionally out of scope).
- OCR (intentionally out of scope).
- Arbitrary blob and unknown UTI capture (intentionally out of scope).

**What was NOT changed:**
- No new capture types (no arbitrary blob, no unknown UTI).
- No OCR or PDF text extraction.
- No PDF content indexing.
- No full PDF viewer or page navigation.
- No embedded resource inspection.
- No network upload or cloud sync.
- No UI redesign.
- No third-party dependencies.

**Next recommended phase:** Phase 15 — Polish (HEIC/GIF/BMP support, storage
warnings, richer preview UI).

---

## Phase 14 Implemented — PDF Capture

**Status:** IMPLEMENTED.

Phase 14 adds safe PDF clipboard capture for actual PDF pasteboard bytes
while preserving the app's privacy and storage model.

**What was implemented:**
- PDF pasteboard detection (com.adobe.pdf, public.pdf).
- PDF session entries stored in memory only.
- Optional PDF thumbnail generation (first page, 256px max) via PDFKit.
- Optional PDF page count metadata via PDFKit.
- Copy/paste-back of PDF entries (com.adobe.pdf + public.pdf + [PDF] fallback).
- Explicit-save PDF persistence using blob files + SwiftData metadata.
- Blob storage shared with images (unified BlobStorageManager).
- Clear Saved History and Clear All Data PDF blob cleanup.
- Privacy/onboarding updated to disclose PDF capture.
- Capture priority: fileReference > url > image > pdf > richText > html > plainText URL > plainText > none.
- PDF size caps: 25 MB session, 25 MB saved.

**What was NOT implemented:**
- No arbitrary blob/unknown UTI capture.
- No PDF file references treated as PDF content (Finder PDF copies remain file references).
- No PDF text extraction.
- No OCR.
- No PDF content indexing.
- No embedded resource inspection.
- No PDF viewer or page navigation.
- No full PDF editing.
- No external resource loading from PDFs.

**Files created:**
- `Sources/.../PDFClipboardPayload.swift` — PDF payload model for session memory.
- `Sources/.../PDFCaptureLimits.swift` — PDF size cap constants.
- `Sources/.../PDFThumbnailer.swift` — PDFKit thumbnail/page-count generation.

**Files modified:**
- `PasteboardReader.swift` — `hasPDFType()`, `readPDFData()`, `PDFReadResult`.
- `PasteboardAccessController.swift` — `hasPDFType()`, `safeReadPDF()`.
- `ClipboardCapturePlanner.swift` — `.pdf` candidate, priority reordered.
- `ClipboardNormalizer.swift` — `makePDFEntry()`, `computePDFHash()`.
- `ClipboardMonitor.swift` — PDF read and capture pipeline.
- `PasteboardWriter.swift` — `writePDF()`, `writePDFFallbackText()`.
- `BlobStorageManager.swift` — `savePDF()` method.
- `SavedHistoryEntry.swift` — `pdfPageCount` field, `.pdf` icon mapping.
- `SavedHistoryStore.swift` — PDF blob-aware save/delete/clear, PDF size cap, search.
- `QuickSwitcherView.swift` — PDF thumbnail display.
- `SavedHistoryView.swift` — PDF rows with thumbnail, missing-file state.
- `PasteboardDiagnostics.swift` — `hasPDF` field.
- `OnboardingView.swift` — PDF capture privacy disclosure.

---

## Phase 13A Implemented — Image QA Hardening

**Status:** IMPLEMENTED.

Phase 13A is a QA hardening phase for existing image capture. No new capture types
or features were added. The focus was on testing, diagnostics, blob cleanup, and
pasteback hardening.

**What was implemented:**
- PasteboardDiagnostics extended with image fields: hasImage, imageTypes,
  imageByteCountByType, chosenImageType, imageWithinSessionCap, firstItemImageTypeOrder.
- No image data dumped in diagnostics — UTIs and byte counts only.
- Blob edge case hardening: missing blob read returns nil, missing blob delete
  does not crash, corrupted relative paths rejected, deleteAll when directory
  absent handled, totalBytes with multiple blobs verified.
- Pasteback hardening tests: original image type included, TIFF fallback present,
  plain text [Image] fallback present, missing/invalid blob handled gracefully.
- 47 new Phase 13A tests (588 total, all passing).
- QA results template created at QA/Results-Phase-13A-Image-QA.md.
- Alpha 0.2.0 release notes at Release/Alpha-0.2.0-Image-QA-Notes.md.
- TESTING.md updated with Phase 13A manual QA workflow.

**Files created:**
- `Tests/.../Phase13ATests.swift` — Image diagnostics, blob edge case, pasteback, regression tests.
- `QA/Results-Phase-13A-Image-QA.md` — Manual QA template with test matrices.
- `Release/Alpha-0.2.0-Image-QA-Notes.md` — Release notes for image QA.

**Files modified:**
- `PasteboardDiagnostics.swift` — Added image fields to PasteboardDiagnosticSnapshot and snapshot() factory.
- `Phase10ATests.swift` — Updated PasteboardDiagnosticSnapshot constructors with new image fields.
- `Phase9ATests.swift` — Updated PasteboardDiagnosticSnapshot constructors with new image fields.
- `ARCHITECTURE.md` — Updated to reflect Phase 13A completion.
- `TESTING.md` — Added Phase 13A QA workflow.

**P0/P1 bugs found and fixed:** None in code audit. Image capture code from
Phase 13 was well-structured. The main hardening value is in the tests.

**P2 issues deferred:**
- Target-app-specific paste fidelity variations.
- Thumbnail visual polish.
- Same visual image with different encoding not deduplicating.
- HEIC/GIF/BMP format support.
- Richer image preview/detail viewer.

**What was NOT changed:**
- No new capture types (no PDF, no GIF/HEIC/BMP, no arbitrary blobs).
- No OCR or image analysis.
- No EXIF extraction beyond dimensions.
- No network upload or cloud sync.
- No UI redesign.
- No third-party dependencies.

**Next recommended phase:** Phase 14 — PDF capture, or continue with more
image QA if manual testing surfaces P0/P1 bugs.

---

---

## Phase 12 Design Completed — Image / PDF / Blob Capture

**Status:** DESIGN COMPLETED — no runtime implementation.

Phase 12 is a design-only phase that produced a comprehensive design
proposal for future image, PDF, and blob capture support.

**What was done:**
- Detailed design document created at `Docs/Phase-12-Image-PDF-Blob-Design.md` (16 sections: executive summary, current formats, proposed formats, pasteboard type matrix, storage model options, privacy model, UX model, saved history model, preview/thumbnail strategy, pasteback strategy, hashing/dedup strategy, limits and guardrails, migration strategy, testing strategy, risks and mitigations, recommended implementation phases, final recommendation).
- Design review checklist created at `Docs/Phase-12-Design-Review-Checklist.md` (9 sections: privacy, storage, deletion semantics, UX, pasteback, tests planned, docs planned, implementation split, sign-off).
- Updated `ARCHITECTURE.md` (this section), `README.md`, and `TESTING.md`.

**Key design decisions:**
- **Storage:** File-based blobs under `Application Support/Blobs/` + SwiftData metadata (Option B). Never store blobs inside SwiftData.
- **Scope:** Images first (TIFF, PNG, JPEG), PDFs second, arbitrary blobs deferred past v1 or opt-in only.
- **Privacy:** No OCR, no image analysis, no metadata extraction, explicit save only, session cache under Caches, opt-in capture mode.
- **Size caps:** 10 MB session per item, 25 MB saved per item, 250 MB total saved blob warning.
- **Thumbnails:** 256px JPEG/PNG, generated in background, cached separately.

**What was NOT implemented (explicitly deferred):**
- No image capture at runtime.
- No PDF capture at runtime.
- No arbitrary blob capture at runtime.
- No runtime capture behavior changes.
- No SwiftData model changes.
- No preview/thumbnail rendering.
- No new file storage.
- No new product features.

**Recommended implementation path:**
- Phase 13: Image capture (TIFF, PNG, JPEG) — ✅ Implemented
- Phase 13A: Image QA hardening — ✅ Implemented
- Phase 14: PDF capture.
- Phase 15: Polish (HEIC, GIF, BMP, storage warnings).
- Phase 16: Arbitrary blob capture (conditional, v2+).

**Current supported types remain unchanged:**
Plain text, URL, file reference, rich text (RTF), HTML.

---

## Phase 13 Implemented — Image Capture

**Status:** IMPLEMENTED.

Phase 13 adds safe image clipboard capture for TIFF, PNG, and JPEG image
bytes while preserving the app's privacy and storage model.

**What was implemented:**
- Image pasteboard detection (TIFF, PNG, JPEG only — no PDF, GIF, HEIC, BMP).
- Image session entries stored in memory only.
- Thumbnail generation (256px max dimension, PNG output, aspect-ratio preserved).
- Copy/paste-back of image entries (original UTI + TIFF fallback).
- Explicit-save image persistence using blob files + SwiftData metadata.
- Blob storage under `~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/`.
- Blob storage inspector support (total blob directory size in StorageInspector/Preferences).
- Clear Saved History and Clear All Data blob cleanup (best-effort, no secure deletion guarantee).
- Privacy/onboarding updated to disclose image capture, blob storage path, and limitations.
- Capture priority: fileReference > url > image > richText > html > plainText URL > plainText > none.
- Size caps: 10 MB session, 25 MB saved, 250 MB blob storage warning.

**What was NOT implemented (explicitly deferred):**
- No PDF capture.
- No arbitrary blob/unknown UTI capture.
- No GIF, HEIC, BMP image format support.
- No OCR or image analysis.
- No EXIF metadata extraction beyond basic dimensions.
- No full image viewer.
- No network upload, no cloud sync.
- No file-content capture from Finder image file references.
- Finder image file copies remain file references, not image blob capture.

**Files created:**
- `Sources/.../ImageClipboardPayload.swift` — Image payload model for session memory.
- `Sources/.../ImageCaptureLimits.swift` — Size cap constants.
- `Sources/.../ImageThumbnailer.swift` — Thumbnail generation (NSImage/CGImage).
- `Sources/.../BlobStorageManager.swift` — Blob file storage (write, read, delete, bulk).

**Files modified:**
- `PasteboardReader.swift` — `hasImageType()`, `readImageData()`, `ImageReadResult`.
- `PasteboardAccessController.swift` — `hasImageType()`, `safeReadImage()`.
- `ClipboardCapturePlanner.swift` — `.image` candidate, priority reordered.
- `ClipboardNormalizer.swift` — `makeImageEntry()`, `computeImageHash()`.
- `ClipboardMonitor.swift` — Image read and capture pipeline.
- `PasteboardWriter.swift` — `writeImage()` with TIFF fallback.
- `PasteboardDiagnostics.swift` — `.image` case in candidate switch.
- `SavedHistoryEntry.swift` — `blobIDRaw`, `blobKindRaw`, `blobUTI`, `blobByteCount`, `blobSHA256`, `blobRelativePath`, `thumbnailRelativePath`, `imageWidth`, `imageHeight` optional fields.
- `SavedHistoryStore.swift` — Blob-aware save/delete/clear with size cap enforcement.
- `SessionHistoryStore.swift` — Image entries remain memory-only (no changes needed).
- `StorageInspector.swift` — `blobDirectorySizeBytes` and `totalStorageSizeBytes` in `StorageStatus`.
- `QuickSwitcherView.swift` — Thumbnail display for image rows.
- `SavedHistoryView.swift` — Image rows with thumbnail, missing-file state, disabled Copy/Paste.
- `PreferencesView.swift` — Blob storage size display.
- `PreferencesViewModel.swift` — Blob storage fields and warning threshold.
- `OnboardingView.swift` — Updated privacy copy for image capture.
- `AppCoordinator.swift` — `BlobStorageManager.deleteAllBlobs()` in `performClearAllData()`.

---

---

## Table of Contents

1. [Product Vision](#1-product-vision)
2. [Recommended V1 Scope](#2-recommended-v1-scope)
3. [App Surfaces](#3-app-surfaces)
4. [User Experience](#4-user-experience)
5. [Shortcut Strategy](#5-shortcut-strategy)
6. [Clipboard System](#6-clipboard-system)
7. [History Model](#7-history-model)
8. [Data Model](#8-data-model)
9. [Storage Architecture](#9-storage-architecture)
10. [Technical Architecture](#10-technical-architecture)
11. [Data Flow](#11-data-flow)
12. [Paste-Back Strategy](#12-paste-back-strategy)
13. [Metal Decision](#13-metal-decision)
14. [Privacy and Security](#14-privacy-and-security)
15. [Performance Strategy](#15-performance-strategy)
16. [Error Handling and Recovery](#16-error-handling-and-recovery)
17. [Testing Strategy](#17-testing-strategy)
18. [Build Phases](#18-build-phases)
19. [Distribution Plan](#19-distribution-plan)
20. [Open Questions](#20-open-questions)
21. [Implementation Guardrails](#21-implementation-guardrails)

---

## 1. Product Vision

### Product Promise

The clipboard history macOS should have shipped: invisible until needed, fast when invoked, and trustworthy because it is local-first, explicit about what it stores, and honest about macOS permission behavior.

### Target User

Power users who copy and paste constantly: developers, writers, designers, researchers, and anyone who has lost a piece of copied text to a single careless copy. The user does not want a complicated productivity suite. They want to summon something copied recently and get back to the previous app quickly.

### Core Pain Point

`⌘V` only pastes the last copied item. Copying something new replaces the previous item. A clipboard manager restores the recent working context without forcing the user to hunt through source documents, browser tabs, chats, or code windows.

### Main Product Loop

Copy something → the app notices the pasteboard changed → if capture is allowed and the source is not excluded, the app records a normalized entry → user presses the configured shortcut → Quick Switcher appears → user selects an item → the app places that item on the pasteboard → if Accessibility permission is granted and direct paste is enabled, the app attempts to paste it into the previously active app → otherwise the item remains copied and the user presses `⌘V`.

The loop should feel instant. It must also be honest: direct paste is best-effort, not guaranteed.

### Apple-Like Principles

- **Invisible by default.** The app lives in the menu bar and appears only when invoked.
- **One thing, well.** The daily interface is the Quick Switcher. Management surfaces stay secondary.
- **Native feel.** Use AppKit for macOS integration and SwiftUI for view composition.
- **No surprises.** No hidden network activity, no analytics, no telemetry, no undisclosed disk persistence.
- **User owns their data.** Everything is local. The user can pause capture, exclude apps, clear the session, delete saved history, and inspect storage.
- **Ask only when needed.** Clipboard access, Accessibility for auto-paste, and launch at login are separate decisions.
- **Graceful degradation.** If pasteboard access or Accessibility is denied, the shortcut and copy-only behavior still work.

### Non-Goals for V1

- Cloud sync or iCloud sync
- AI summarization, smart categorization, semantic embeddings, or remote processing
- Browser extension
- Mobile companion app
- Team/shared clipboard features
- Full-fidelity preservation of every private pasteboard type
- Finder cut/move semantics preservation
- Unknown raw UTI capture by default
- Multi-paste mode
- Arbitrary shortcut recorder
- Thumbnail generation
- Metal rendering
- Automatic software updates
- Mac App Store distribution
- Encryption at rest
- Secure deletion guarantees
- Session persistence across quit or crash

---

## 2. Recommended V1 Scope

### Build in V1

- Background clipboard monitor using `NSPasteboard.general.changeCount` polling.
- Pasteboard access handling for macOS 15.4+ using `NSPasteboard.accessBehavior` where available.
- Current session history:
  - metadata and text representations in memory;
  - temporary binary blobs only in an app-specific cache directory;
  - cleared on normal quit, explicit clear, and next-launch cleanup after crash.
- Quick Switcher:
  - keyboard-first;
  - single selection;
  - single copy/paste action;
  - no multi-paste in v1.
- Menu bar app:
  - custom `NSStatusItem`;
  - `NSMenu`;
  - pause/resume;
  - session count;
  - clear session;
  - open management window;
  - preferences.
- Paste-back:
  - copy selected item to pasteboard;
  - optionally simulate `⌘V` into previous app;
  - requires Accessibility;
  - falls back to copy-only.
- Saved history:
  - explicit user save only;
  - persisted with SwiftData;
  - saved blobs under Application Support.
- Basic search:
  - session search in memory;
  - saved search via SwiftData predicates.
- App exclusions:
  - user-managed list;
  - applied before reading full pasteboard content when possible.
- Privacy onboarding:
  - clipboard access explanation;
  - temporary cache explanation;
  - saved plaintext explanation;
  - Accessibility explanation;
  - no-network promise explained correctly.
- Preferences window:
  - capture mode;
  - paste mode;
  - shortcut preset;
  - session limit;
  - app exclusions;
  - launch at login;
  - storage management;
  - privacy/permissions status.
- Launch at login via `SMAppService.mainApp`.
- Developer ID signing, hardened runtime, notarization, and DMG packaging.
- Zero third-party runtime dependencies.

### Postpone to V1.1 or V2+

- Multi-paste mode.
- Arbitrary shortcut recorder.
- Favorites, pins, collections, tags, labels.
- Saved history appearing directly inside the Quick Switcher.
- Rich visual previews and thumbnails for images/PDFs.
- Full RTF/HTML visual rendering in the Quick Switcher.
- Raw unknown pasteboard UTI capture.
- Restore previous clipboard after paste.
- Clear-on-sleep/lock user setting.
- Crash session restoration.
- Automatic updates.
- Mac App Store sandboxed build.
- Metal rendering.

### Why This Scope Is Right

The original architecture mixed a focused v1 with several risky v2 behaviors. The revised v1 keeps the product valuable while removing the highest-risk implementation areas:

- nonactivating keyboard-focused panels;
- multi-paste focus juggling;
- unknown raw UTI capture;
- false "memory-only" session claims while writing blobs to Application Support;
- false "no network entitlement" claims in a non-sandboxed build;
- assuming pasteboard reads require no user-visible permission state.

A focused v1 should prove four things:

1. Clipboard changes can be captured reliably without violating user trust.
2. The Quick Switcher can be fast and native.
3. Copy-only always works.
4. Direct paste works often enough to be useful, while failure remains graceful.

---

## 3. App Surfaces

### Menu Bar App

Use a custom `NSStatusItem`, not SwiftUI `.menuBarExtra`.

Reasoning:

- Better AppKit control over dynamic menu items.
- Easier coordination with `NSPanel`, `NSWindowController`, and activation policy.
- Fewer lifecycle surprises for a background agent app.
- More explicit ownership for a solo developer.

The status item displays a template clipboard icon. Clicking opens an `NSMenu`.

Menu:

```text
Open Clipboard History        ⌘⇧V
──────────────────────────────────
● Capturing / ⏸ Paused
Session: 47 items
Paste Mode: Direct / Copy Only
──────────────────────────────────
Clear Current Session…
Open [AppName]…
Preferences…
──────────────────────────────────
Quit [AppName]
```

### Background Agent

The app runs as a menu bar/background agent with `LSUIElement = YES`.

V1 should not attempt complex Dock icon switching. A management window can still be shown from an agent app. Keeping the Dock icon hidden in v1 avoids activation-policy edge cases. A future release can add an optional Dock icon after window activation behavior is validated.

The app itself owns the monitor, stores, and UI controllers. There is no separate daemon, helper, login item helper, XPC service, or privileged component in v1.

### Quick Switcher

The Quick Switcher is an `NSPanel` hosting SwiftUI via `NSHostingView`.

V1 panel policy:

- Prefer a key/activating panel that can reliably accept keyboard input.
- Record the previous app before the panel opens.
- Hide the panel before attempting direct paste.
- Do not require `.nonactivatingPanel` for v1.
- Do not keep the panel open while pasting into another app in v1.

This intentionally trades a small focus transition for reliability. The earlier "nonactivating but keyboard-focused" design is a focus-management trap and should not be used in v1.

Panel behavior:

- Appears near cursor.
- Clamped to current screen visible frame.
- Uses system material.
- Supports fullscreen Spaces with `.canJoinAllSpaces` and `.fullScreenAuxiliary`.
- Closes on selection, Escape, app deactivation, or explicit toggle.
- Does not rely solely on `NSEvent.addLocalMonitorForEvents` for outside clicks, because local monitors only see events delivered to this app.

### Management Window

A standard AppKit `NSWindowController` hosts SwiftUI content for saved history, session management, and settings entry points.

Use `NSApplication.shared.activate(ignoringOtherApps: true)` before presenting the management window from the menu bar. Keep the Dock icon hidden for v1.

### Preferences Window

A SwiftUI preferences view hosted in an AppKit window is acceptable. It contains:

- Privacy and permissions status.
- Capture mode.
- Paste mode.
- Shortcut preset.
- Session limit.
- App exclusions.
- Launch at login.
- Storage usage and clear-data actions.

### Onboarding Window

A modest centered window shown only on first launch until acknowledged. It is not fullscreen and not a sheet attached to another window.

Onboarding must not pretend the app can silently read everything forever. It explains pasteboard access behavior, macOS prompts, disk storage, and paste-back permission separately.

---

## 4. User Experience

### First Launch Flow

1. App launches.
2. Onboarding appears.
3. Screen 1: Product explanation.
4. Screen 2: Privacy and storage explanation.
5. Screen 3: Permission and behavior choices:
   - Capture mode: Text + URLs by default, or All supported content.
   - Paste mode: Direct paste when Accessibility is granted, or Copy only.
   - Accessibility prompt button for direct paste.
   - Launch at login toggle.
6. Done: app settles into menu bar.
7. A short menu-bar popover or in-app toast says: "Press `⌘⇧V` to open clipboard history."

### Privacy Reminder

Use this wording as the baseline:

> **Your clipboard history stays on your Mac.**
>
> This app reads clipboard contents so it can show your recent history. That may include passwords, personal notes, screenshots, files, and other sensitive data.
>
> Current-session text and metadata are kept in memory. If you enable capture of images, PDFs, or other large supported items, those temporary blobs may be written to an app cache and deleted when the session is cleared or on the next launch cleanup. Saved items are stored on disk in plaintext until you delete them.
>
> Nothing is sent to a server. There is no analytics, telemetry, cloud sync, or advertising code. You can pause capture, exclude apps, clear the current session, or delete saved history at any time.

Important wording rules:

- Do not say "session is memory-only" unless binary capture is disabled.
- Say "temporary blobs may be written to an app cache" when binary capture is enabled.
- Say saved history is plaintext.
- Say no networking is a code/product promise, not an entitlement guarantee for non-sandboxed builds.
- Explain macOS may ask whether the app is allowed to access clipboard contents.

### Permissions Screen

Show a persistent permissions/status section in Preferences:

```text
Clipboard access: Allowed / Ask / Denied / Unknown
Auto-paste Accessibility: Enabled / Disabled
Input Monitoring: Not used
Launch at login: Enabled / Disabled
Notifications: Not used in v1
Network: No networking code; non-sandboxed build is audited
Storage: Session memory + optional cache blobs; saved plaintext
```

### Quick Switcher Behavior

Layout:

1. Search field.
2. Recent session list.
3. Footer with item count, paste mode, and permission state.

Keyboard:

- Type to search.
- `↑` / `↓` moves selection.
- `Return` copies/pastes selected item.
- `⌘S` saves selected item.
- `⌫` deletes selected item from session.
- `Escape` closes.
- `⌘,` opens Preferences only when the app/window is active.

No multi-paste in v1.

### Quick Switcher Empty States

- No session items: "Nothing copied yet. Start copying and your history will appear here."
- Search no results: "No results for '[query]'."
- Pasteboard access denied: "Clipboard access is denied. Open System Settings to allow clipboard history."
- Capture paused: "Capture is paused."

### Paste Action UX

If paste mode is copy-only:

- Put the item on the pasteboard.
- Hide panel.
- Show in-app toast: "Copied — press `⌘V` to paste."

If paste mode is direct:

- Put the item on the pasteboard.
- Hide panel.
- If Accessibility is not trusted, fall back to copy-only.
- If the previous app cannot be activated or paste cannot be confirmed, leave item on pasteboard and show: "Copied — press `⌘V` if it did not paste."

Do not show blocking alerts during paste.

### Saved History Behavior

Saved items persist across restarts and are shown in the management window.

The Quick Switcher is session-first and does not show all saved items in v1. This keeps the fast interface small and predictable.

### Current Session Behavior

The current session is ephemeral:

- Text, URLs, metadata, and small representations live in memory.
- Optional large binary capture uses cache blobs, not Application Support.
- Session rows are cleared on quit, explicit clear, or next-launch crash cleanup.
- Saved history is not deleted when the session is cleared.

### Overflow State

Default session limit: 100 items.

V1 limit bounds:

- minimum: 10;
- default: 100;
- recommended maximum: 500;
- hard maximum: 1,000.

When the session exceeds the limit:

- Evict the oldest session row.
- If the row is saved, evict only the session row; do not delete the saved record.
- If the row has unsaved cache blobs, delete those blobs.
- Show one non-blocking banner per session when the limit is first exceeded.

Correct rule:

> Saving protects saved history from deletion. It does not pin the session row forever.

This fixes the original contradiction where saved items were "never evicted" but the session also had a fixed limit.

### Fullscreen and Multi-Display

- Use `NSScreen.screens` and `NSEvent.mouseLocation`.
- Pick the screen containing the cursor.
- Clamp to `visibleFrame` with 8pt margin.
- Use fixed v1 panel dimensions, e.g. 420pt × 480pt.
- Use `.canJoinAllSpaces` and `.fullScreenAuxiliary`.
- Test fullscreen Safari, Xcode, Keynote, Terminal, and a second display.

### Accessibility of UI

- All controls have labels and hints.
- Quick Switcher list supports VoiceOver selection announcements.
- Keyboard-only navigation works.
- Reduced motion disables panel animations.
- Color is never the only status indicator.
- No system notification permission is requested in v1.

---

## 5. Shortcut Strategy

### Shift + V Is Not Viable

Plain `⇧V` types uppercase "V". It cannot be used as a global clipboard shortcut without interfering with normal typing. Do not implement or offer it.

### Default Shortcut

Recommended default: `⌘⇧V`.

This is a product tradeoff, not a universal truth. It may conflict with "Paste and Match Style" in writing apps. Onboarding must say this plainly and offer alternatives.

Recommended presets:

| Shortcut | Notes |
|---|---|
| `⌘⇧V` | Familiar paste-related default; conflicts with Paste and Match Style. |
| `⌘⌥V` | Good alternative; Finder has context-specific meaning after cut/move operations. |
| `⌃⌥V` | Lower conflict risk; less ergonomic. |
| `⌘⇧Space` | Possible alternative; check user system shortcuts. |

Do not ship an arbitrary shortcut recorder in v1 unless it is fully tested across keyboard layouts. A small set of presets is safer.

### Native Implementation

Use Carbon `RegisterEventHotKey`, isolated behind `ShortcutManager`.

Reasoning:

- Does not require Accessibility.
- Does not require Input Monitoring.
- Avoids a global event tap.
- Works well for registered modifier/key combinations.
- Is a pragmatic legacy API choice and should be wrapped so it can be replaced later.

Do not claim Carbon is modern. It is a stable legacy API commonly used for this need.

### Input Monitoring

Input Monitoring is not required for v1.

Do not use `CGEventTap` for the shortcut. A keyboard event tap would add permission friction and privacy concerns.

### Shortcut Validation

V1 preset validation:

- Do not allow `⌘V`.
- Do not allow plain letter shortcuts.
- Do not allow single-modifier plain character shortcuts such as `⇧V`.
- Show conflict warnings for known macOS and common app shortcuts.
- If Carbon registration fails, keep the previous shortcut and show an in-app error.

### Permissions Table

| Feature | Permission / User State |
|---|---|
| Global shortcut via Carbon hot key | No Accessibility or Input Monitoring permission |
| Reading `NSPasteboard` contents | May be governed by macOS pasteboard access behavior on macOS 15.4+ |
| Writing `NSPasteboard` | No separate TCC permission expected |
| Direct paste via synthetic `⌘V` | Accessibility trust required |
| Launch at login | User-controlled Login Items state via `SMAppService.mainApp` |
| App icons/source app metadata | No special permission expected |
| Network access prevention | Not entitlement-enforced unless sandboxed |

---

## 6. Clipboard System

### Monitoring Reality

macOS does not provide a general push API for clipboard-history apps. Polling `NSPasteboard.general.changeCount` remains the right foundation.

`changeCount` polling should not read clipboard contents. Content reads happen only after a changed count, debounce, policy checks, and permission checks.

### Polling Algorithm

`ClipboardMonitor` owns:

- `lastChangeCount`;
- `isPaused`;
- `selfWriteUntil`;
- source snapshot;
- debounce task;
- access state.

Every 0.5 seconds:

1. Read `NSPasteboard.general.changeCount` on the main actor.
2. If unchanged, return.
3. Snapshot `NSWorkspace.shared.frontmostApplication` immediately.
4. If self-write suppression is active, update `lastChangeCount` and return.
5. If capture is paused, update `lastChangeCount` and return.
6. Start/restart debounce.
7. After debounce silence, inspect pasteboard access and item types.
8. Apply exclusion and transient/concealed rules.
9. Read supported content only.
10. Normalize and store.

### Debouncing

Default debounce: 120ms.

Some apps write several pasteboard representations in quick sequence. Debounce should restart while `changeCount` continues changing.

After debounce, read once.

### Pasteboard Access Behavior

On macOS 15.4+, `NSPasteboard.accessBehavior` can indicate whether pasteboard content access is allowed, denied, or will ask.

Architecture requirements:

- Add `PasteboardAccessController`.
- Surface access state in Preferences.
- Do not spin or repeatedly trigger alerts when access is denied.
- If access is denied, update menu/Quick Switcher state and stop content reads until the state changes or the user acts.
- If access is ask/unknown, perform the smallest reasonable read only when capture is actually needed.
- Treat access prompts as a user-trust moment, not an implementation detail.

Fallback for macOS 15.0-15.3:

- Use availability checks.
- Behave conservatively.
- Expect content read failures and nil data.
- Present the same UI states where possible.

### Type Inspection Before Full Reads

Before calling `data(forType:)` or forcing large data materialization:

1. Inspect pasteboard item types.
2. Check marker types.
3. Decide whether the item is supported.
4. Check size limits where size is available or can be inferred.
5. Read only the representations needed for v1.

Do not eagerly read all types.

### Special Pasteboard Marker Types

Respect common clipboard-manager marker conventions:

| Marker | Behavior |
|---|---|
| `org.nspasteboard.TransientType` | Skip capture. |
| `org.nspasteboard.ConcealedType` | Skip by default or store masked metadata only. |
| `org.nspasteboard.AutoGeneratedType` | Skip by default unless user enables advanced capture. |
| `org.nspasteboard.source` | Prefer as source metadata when present. |
| `com.apple.is-remote-clipboard` | Mark as Universal Clipboard when present. |

These markers are not a full Apple API contract, but respecting them is good clipboard-manager citizenship and better privacy.

### Supported Content Types for V1

Use `NSPasteboard.PasteboardType` constants and UTType identifiers where possible. Do not hardcode obsolete or private identifiers as the primary path.

Capture support:

| Kind | V1 behavior |
|---|---|
| Plain text | Capture string in memory. |
| URL | Capture URL string and display as link. |
| File URL | Capture file reference only; do not read file contents. |
| RTF | Capture RTF data if under size limit; extract plain text. |
| HTML | Capture HTML data if under size limit; extract plain text via `NSAttributedString` import where practical. |
| Image | Optional based on capture mode; write to cache blob under size limits. |
| PDF | Optional based on capture mode; write to cache blob under size limits. |
| Color | Capture color representation if safely decodable. |
| Unknown/private types | Metadata only in v1; no raw data capture by default. |

Important: multiple representations of one pasteboard item are not multiple clipboard items. They are alternate representations of the same item.

### Pasteboard Item Model

Correct model:

```text
ClipboardEntry
  items: [ClipboardItem]

ClipboardItem
  preferredKind
  representations: [PasteboardRepresentation]
```

A single copied rich text selection may have plain text, RTF, and HTML representations. That is one `ClipboardItem`.

A Finder copy of multiple files may be one `ClipboardEntry` with multiple `ClipboardItem` values.

### Unknown Types

V1 does not store raw unknown data.

Unknown/private types:

- Store type identifiers.
- Store source app if known.
- Store preview: "Unsupported pasteboard type".
- Do not paste-back unknown raw data.
- Do not persist unknown data to saved history.

Advanced raw capture can be a v2 opt-in with clear warnings.

### Lazy Pasteboard Providers

Some pasteboard owners provide data lazily. Reading data can block, time out, return nil, or force another app to materialize large content.

Rules:

- Avoid unnecessary reads.
- Use size caps.
- Set a read budget.
- Treat nil data as normal.
- Catch pasteboard communication exceptions if bridging Objective-C APIs can raise.
- Never block the main UI for large reads.

### Source App Metadata

`NSPasteboard` does not reliably expose the writer app.

Source resolution priority:

1. `org.nspasteboard.source` marker if present and parseable.
2. Snapshot of `NSWorkspace.shared.frontmostApplication` taken immediately when `changeCount` changed.
3. Unknown source.

Do not infer Universal Clipboard from Finder being frontmost. Use `com.apple.is-remote-clipboard` if present. Otherwise show "Unknown source."

### App Exclusion

Exclusion must happen before reading full content when possible.

Flow:

1. `changeCount` changed.
2. Snapshot frontmost app immediately.
3. Debounce.
4. Inspect marker/source types only.
5. Resolve source by marker or snapshot.
6. If source bundle ID is excluded, update `lastChangeCount` and skip content read.
7. Otherwise read supported content.

This prevents an excluded app's content from being read after the user switches apps during debounce.

### Self-Write Detection

When the app writes a selected entry back to the pasteboard:

- Mark `selfWriteUntil = now + 500ms`.
- Include an internal self-write nonce if a private marker is acceptable.
- Update `lastChangeCount` after the write.
- Skip captures while self-write suppression is active.

A simple Boolean with a 200ms timeout is too fragile. Use a timestamp window and record the write count.

### Sleep / Wake Behavior

- On sleep: pause monitor and record current `changeCount`.
- On wake: set `lastChangeCount` to current `changeCount` without capture.
- Resume polling.
- Do not capture pasteboard changes that occurred while asleep.

### Capture Modes

V1 settings:

```text
Text + URLs       default
All supported     includes images/PDFs under caps
Paused            no capture
```

Recommended default: **Text + URLs**.

This avoids silently caching screenshots, PDFs, and other large sensitive content before the user understands the implications.

### Large Item Handling

If "All supported" capture is enabled:

- Per-item binary capture cap: default 25 MB.
- Total session cache cap: default 250 MB.
- Store temporary session blobs under Caches, not Application Support.
- Exclude cache blobs from backups.
- Delete blobs when session item is deleted, session is cleared, app quits normally, or next launch cleanup runs after crash.
- Store only a file reference in memory once written.

Do not claim these items are memory-only.

---

## 7. History Model

### Current Session History

`SessionHistoryStore` is an actor managing an ordered newest-first list of `ClipboardEntry` values.

Memory vs disk rule:

- Text and metadata: memory only.
- Optional binary session blobs: cache directory.
- Saved items: SwiftData + Application Support blobs.

The user-facing wording is "current session is temporary," not "current session is memory-only" unless binary capture is disabled.

### Defaults and Limits

- Default limit: 100.
- Minimum: 10.
- Recommended maximum shown in UI: 500.
- Hard maximum: 1,000.
- Overflow policy default: warn once, then replace oldest session row.

### Saved History

Saved history is explicit and durable.

- User must save an item.
- Saved records survive restart.
- Saved content is stored in plaintext.
- Saved blobs live in Application Support.
- Saved history is managed in the management window.
- No auto-save, no auto-expiry in v1.

### Lifecycle

```text
Pasteboard changes
       │
       ▼
Entry captured into current session
       │
       ├─ User copies/pastes from switcher
       │       └─ entry remains in session
       │
       ├─ User saves
       │       ├─ saved record created in SwiftData
       │       ├─ saved blobs copied into Application Support
       │       └─ session row gets savedEntryID
       │
       ├─ User deletes from session
       │       ├─ session row removed
       │       └─ unsaved cache blobs deleted
       │
       ├─ Session overflow
       │       ├─ oldest session row evicted
       │       ├─ saved record remains if saved
       │       └─ unsaved cache blobs deleted
       │
       └─ Clear session / quit
               ├─ all session rows removed
               ├─ unsaved cache blobs deleted
               └─ saved records untouched
```

### Save Flow

1. User selects a session entry and presses `⌘S` or clicks Save.
2. `SavedHistoryStore` creates a `SavedHistoryEntry`.
3. Any session cache blobs are copied into saved `Blobs/`.
4. SwiftData record is inserted.
5. Session entry is updated with `savedEntryID`.
6. UI shows saved indicator.

### Delete Flow

Delete from session:

- Remove row.
- Delete only unsaved session cache blobs.
- Do not delete saved history.

Delete from saved:

- Delete SwiftData record.
- Delete saved blobs.
- If still present in session, clear `savedEntryID`.

Clear current session:

- Confirm.
- Remove all session rows.
- Delete all session cache blobs.
- Reset overflow warning state.

Clear all data:

- Clear session.
- Delete saved SwiftData records.
- Delete saved blobs.
- Delete caches.
- Optionally reset onboarding/privacy acknowledgement.
- Do not promise secure deletion.

---

## 8. Data Model

### Overview

The original `ClipboardPayload` model conflated:

- a pasteboard write event;
- multiple pasteboard items;
- multiple representations of the same item.

The revised model separates these.

### ClipboardEntry

Memory model for one pasteboard change.

```swift
struct ClipboardEntry: Identifiable, Sendable {
    let id: UUID
    let capturedAt: Date
    let source: ClipboardSource
    let items: [ClipboardItem]
    let contentHash: String
    let preview: ClipboardPreview
    let changeCount: Int

    var savedEntryID: UUID?
}
```

### ClipboardItem

One logical pasteboard item.

```swift
struct ClipboardItem: Identifiable, Sendable {
    let id: UUID
    let preferredKind: ClipboardKind
    let representations: [PasteboardRepresentation]
    let searchableText: String?
}
```

Examples:

- Copied plain text with RTF and HTML variants: one `ClipboardItem`, several representations.
- Copied three Finder files: one `ClipboardEntry`, three `ClipboardItem` values.
- Copied image with TIFF and PNG variants: one `ClipboardItem`, several representations.

### ClipboardKind

```swift
enum ClipboardKind: String, Codable, Sendable {
    case plainText
    case richText
    case html
    case url
    case fileReference
    case image
    case pdf
    case color
    case mixed
    case unsupported
}
```

### PasteboardRepresentation

```swift
struct PasteboardRepresentation: Identifiable, Codable, Sendable {
    let id: UUID
    let typeIdentifier: String
    let storage: RepresentationStorage
    let byteCount: Int?
}
```

### RepresentationStorage

```swift
enum RepresentationStorage: Codable, Sendable {
    case string(String)
    case data(Data)
    case blob(filename: String, scope: BlobScope)
    case urlString(String)
    case fileURLString(String)
    case omitted(reason: OmissionReason)
}
```

### BlobScope

```swift
enum BlobScope: String, Codable, Sendable {
    case sessionCache
    case saved
}
```

### OmissionReason

```swift
enum OmissionReason: String, Codable, Sendable {
    case unsupportedType
    case exceedsSizeLimit
    case pasteboardAccessDenied
    case transient
    case concealed
    case sourceAppExcluded
    case readFailed
}
```

### ClipboardSource

```swift
struct ClipboardSource: Codable, Sendable {
    let bundleIdentifier: String?
    let displayName: String?
    let markerSource: String?
    let isUniversalClipboard: Bool
    let confidence: SourceConfidence
}
```

```swift
enum SourceConfidence: String, Codable, Sendable {
    case marker
    case frontmostAppSnapshot
    case unknown
}
```

### ClipboardPreview

```swift
struct ClipboardPreview: Codable, Sendable {
    let title: String
    let subtitle: String?
    let iconName: String
    let searchableText: String?
}
```

### SavedHistoryEntry

Persisted via SwiftData.

Keep v1 schema simple. Do not define collections, favorites, pins, or labels until UI exists.

```swift
@Model
final class SavedHistoryEntry {
    @Attribute(.unique) var id: UUID

    var capturedAt: Date
    var savedAt: Date

    var preferredKindRaw: String
    var previewTitle: String
    var previewSubtitle: String?
    var searchableText: String?

    var sourceDisplayName: String?
    var sourceBundleIdentifier: String?
    var contentHash: String

    // Codable snapshot of ClipboardItem/representation metadata.
    // Blob files are referenced by filename, not absolute path.
    var entryData: Data

    init(...) { ... }
}
```

Indexes should be added for:

- `capturedAt`;
- `savedAt`;
- `contentHash`;
- `sourceBundleIdentifier`;
- `preferredKindRaw`.

If SwiftData predicate performance is not good enough, add a normalized search field or a small SQLite FTS layer in v2. Do not add a third-party database in v1.

### UserSettings

Stored in UserDefaults.

```swift
struct UserSettings: Codable {
    var sessionHistoryLimit: Int
    var captureMode: CaptureMode
    var pasteMode: PasteMode
    var globalShortcut: ShortcutDefinition
    var isPaused: Bool
    var launchAtLogin: Bool
    var excludedBundleIdentifiers: [String]
    var maxBinaryItemMB: Int
    var maxSessionBlobStorageMB: Int
    var overflowPolicy: OverflowPolicy
    var hasCompletedOnboarding: Bool
    var hasAcknowledgedPrivacyNotice: Bool
}
```

Defaults:

```swift
sessionHistoryLimit = 100
captureMode = .textAndURLs
pasteMode = .pasteDirectlyWhenPermitted
globalShortcut = ⌘⇧V
isPaused = false
launchAtLogin = false
excludedBundleIdentifiers = []
maxBinaryItemMB = 25
maxSessionBlobStorageMB = 250
overflowPolicy = .warnOnceThenReplaceOldest
```

### CaptureMode

```swift
enum CaptureMode: String, Codable {
    case textAndURLs
    case allSupported
    case paused
}
```

### PasteMode

```swift
enum PasteMode: String, Codable {
    case pasteDirectlyWhenPermitted
    case copyOnly
}
```

### OverflowPolicy

```swift
enum OverflowPolicy: String, Codable {
    case warnOnceThenReplaceOldest
    case replaceOldest
    case stopCapturing
}
```

### ShortcutDefinition

```swift
struct ShortcutDefinition: Codable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var displayString: String
}
```

Default:

```text
keyCode = 9 // V on ANSI keyboard
modifiers = command + shift
display = "⌘⇧V"
```

Display string should be recomputed from key code/modifiers where possible. Do not assume ANSI layout for all display cases without testing.

---

## 9. Storage Architecture

### Directory Layout

Use bundle identifier paths, not display-name paths.

```text
~/Library/Application Support/<bundle-id>/
  SavedHistory.store/
  Blobs/

~/Library/Caches/<bundle-id>/
  SessionBlobs/
  PreviewCache/        // optional future use

~/Library/Preferences/<bundle-id>.plist
```

### Settings Storage

Technology: `UserDefaults`.

Content:

- `UserSettings`;
- onboarding acknowledgement;
- privacy acknowledgement;
- shortcut preset;
- launch at login UI state mirror.

### Session Storage

Session rows live in memory.

Session binary blobs, when enabled, live in:

```text
~/Library/Caches/<bundle-id>/SessionBlobs/
```

Requirements:

- Exclude from backup via resource value.
- Delete on normal quit.
- Delete on session clear.
- Delete per item when removed.
- Cleanup entire directory on next launch.
- Enforce size cap.

### Saved History Storage

Technology: SwiftData.

Location:

```text
~/Library/Application Support/<bundle-id>/SavedHistory.store/
```

Saved blob location:

```text
~/Library/Application Support/<bundle-id>/Blobs/
```

Saved history is intentionally backed up by Time Machine unless the user excludes it. This must be documented.

### BlobStore

All blob operations go through one `BlobStore`.

Responsibilities:

- create directories;
- name files safely;
- write atomically;
- copy session cache blob to saved blob;
- delete blobs;
- cleanup cache;
- calculate storage size;
- enforce storage caps;
- set backup exclusion for caches;
- avoid leaking absolute paths into SwiftData.

No other component directly constructs blob file paths.

### Thumbnail Storage

No thumbnail storage in v1.

Do not create a `Thumbnails/` directory until thumbnails are implemented. Empty future directories are noise and migration liability.

### Search

V1:

- session search = in-memory filter over current entries;
- saved search = SwiftData predicate over `searchableText` and metadata.

No separate search index in v1.

### Storage Limits

Defaults:

```text
Session rows: 100
Maximum displayed setting: 500
Hard session maximum: 1,000
Per binary item: 25 MB
Total session binary cache: 250 MB
Saved storage: no automatic deletion; show warnings and management UI
```

### Encryption

No app-level encryption in v1.

Privacy text must say:

- saved history is plaintext;
- session cache blobs are plaintext while present;
- protection depends on macOS account permissions and FileVault;
- app-level encryption may be v2.

### Secure Deletion

V1 does not guarantee secure deletion.

Use `FileManager.removeItem(at:)` and clearly document that deleted data may remain recoverable through filesystem snapshots, backups, SSD wear leveling, or forensic tools.

### Backup Behavior

- Saved history and saved blobs under Application Support are backed up.
- Session cache blobs under Caches are excluded from backup.
- Preferences are backed up as normal.

### Clear Data

"Clear All Data" does:

1. Stop monitor temporarily.
2. Clear session rows.
3. Delete session cache blobs.
4. Delete saved SwiftData records.
5. Delete saved blob files.
6. Reset storage counters.
7. Optionally reset onboarding/privacy acknowledgement.
8. Restart monitor if it was active.

It does not promise secure wipe.

---

## 10. Technical Architecture

### App Lifecycle

Use AppKit lifecycle with SwiftUI hosted where useful.

Recommended structure:

```swift
@main
struct ClipboardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
```

`AppDelegate` creates `AppCoordinator`.

Do not use SwiftUI `.menuBarExtra` in v1.

### Module Overview

```text
AppDelegate
  └─ AppCoordinator (@MainActor)
       ├─ MenuBarController
       ├─ PermissionsController
       │    ├─ PasteboardAccessController
       │    └─ AccessibilityPermissionController
       ├─ ClipboardMonitor (actor)
       │    ├─ PasteboardReader (@MainActor calls)
       │    ├─ ClipboardNormalizer
       │    └─ DeduplicationEngine
       ├─ SessionHistoryStore (actor)
       ├─ SavedHistoryStore (@MainActor)
       ├─ BlobStore (actor or serial queue)
       ├─ PasteboardWriter (@MainActor)
       ├─ PasteController (@MainActor)
       ├─ ShortcutManager (@MainActor)
       ├─ FloatingPanelController (@MainActor)
       ├─ ManagementWindowController (@MainActor)
       ├─ PreferencesWindowController (@MainActor)
       ├─ SettingsManager (@MainActor)
       ├─ LoginItemManager
       └─ PrivacyOnboardingController
```

### AppCoordinator

Main actor.

Responsibilities:

- wire services;
- start/stop monitor;
- handle shortcut fired;
- capture previous app;
- show/hide Quick Switcher;
- route save/delete/clear actions;
- coordinate paste;
- publish app-wide status to menu and UI.

### ClipboardMonitor

Actor.

Responsibilities:

- poll `changeCount`;
- debounce;
- self-write suppression;
- pause/resume;
- source snapshot;
- call pasteboard access controller;
- call reader/normalizer;
- send entries to session store.

`NSPasteboard` access happens on MainActor.

### PasteboardAccessController

Main actor.

Responsibilities:

- query `NSPasteboard.general.accessBehavior` where available;
- maintain access state;
- throttle content-read attempts when denied;
- publish state for Preferences and Quick Switcher;
- avoid repeated prompts.

States:

```swift
enum PasteboardAccessState {
    case unknown
    case allowed
    case ask
    case denied
    case unavailablePre154
}
```

### PasteboardReader

Main actor.

Responsibilities:

- inspect pasteboard items;
- check marker types;
- read supported representations only;
- avoid eager unknown/raw reads;
- return `RawClipboardRead`.

### ClipboardNormalizer

Any actor/background.

Responsibilities:

- build `ClipboardEntry`;
- choose preferred representation;
- extract searchable text;
- compute content hash;
- hand binary data to `BlobStore`;
- build preview.

### BlobStore

Actor or serial queue.

Responsibilities:

- all file writes and deletes;
- cache cleanup;
- backup exclusion;
- storage sizing;
- cap enforcement.

### SessionHistoryStore

Actor.

Responsibilities:

- maintain newest-first array;
- enforce row limit;
- evict oldest session row regardless of saved status;
- delete unsaved blobs via `BlobStore`;
- publish snapshots via `AsyncStream`.

### SavedHistoryStore

Main actor for v1.

Responsibilities:

- SwiftData CRUD;
- copy blobs from session cache to saved storage through `BlobStore`;
- search saved history;
- delete associated saved blobs.

### FloatingPanelController

Main actor.

Responsibilities:

- create `NSPanel`;
- host `QuickSwitcherView`;
- position near cursor;
- clamp to screen bounds;
- show/hide;
- handle Escape/deactivation.

V1 configuration:

```swift
panel.styleMask = [.borderless]
panel.level = .floating
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
panel.hidesOnDeactivate = true
panel.hasShadow = true
panel.backgroundColor = .clear
```

Do not depend on `.nonactivatingPanel` in v1.

### ShortcutManager

Main actor.

Responsibilities:

- register Carbon hot key;
- unregister previous hot key;
- expose registration status;
- handle preset changes;
- callback into coordinator.

### PasteController

Main actor.

Responsibilities:

- write selected entry to pasteboard;
- hide panel;
- activate previous app;
- wait/poll for activation;
- post `⌘V` if Accessibility is trusted;
- fall back to copy-only.

### LoginItemManager

Use `SMAppService.mainApp.register()` / `.unregister()`.

Reflect actual service status in Preferences rather than assuming registration succeeded.

### Notification Strategy

Do not request notification permission in v1.

Use:

- in-app toasts;
- menu text;
- Preferences status rows;
- Quick Switcher footer warnings.

---

## 11. Data Flow

### Copy Event Flow

```text
Timer fires every 0.5s
       │
       ▼
MainActor: read NSPasteboard.general.changeCount
       │
       ├─ unchanged → return
       │
       └─ changed
            │
            ├─ snapshot frontmost app immediately
            ├─ if self-write active → update lastChangeCount, return
            ├─ if paused → update lastChangeCount, return
            └─ restart debounce
                    │
                    ▼
            after debounce silence
                    │
                    ├─ check pasteboard access behavior
                    ├─ if denied → publish denied state, update lastChangeCount, return
                    ├─ inspect item types and markers
                    ├─ if transient/concealed/excluded → update lastChangeCount, return
                    ├─ read supported representations only
                    ├─ normalize entry
                    ├─ dedupe against most recent entry
                    └─ add to SessionHistoryStore
```

### Excluded App Flow

```text
changeCount changed
  snapshot frontmost app
  debounce
  inspect markers/source
  resolve source bundle ID
  if excluded:
      do not read full content
      update lastChangeCount
      return
```

### Switcher Open Flow

```text
Carbon hot key fires
  AppCoordinator.shortcutFired()
    previousApp = NSWorkspace.shared.frontmostApplication
    load latest session snapshot
    FloatingPanelController.show()
      position near cursor
      make key/order front
      focus search field
```

### Paste Selected Flow

```text
User presses Return
  PasteController.paste(entry, previousApp)
    PasteboardWriter.write(entry)
    FloatingPanelController.hide()
    if pasteMode == copyOnly:
        show "Copied — press ⌘V"
        return

    if !AXIsProcessTrusted():
        show "Copied — enable Accessibility for auto-paste"
        return

    if previousApp is nil or terminated:
        show "Copied — press ⌘V"
        return

    previousApp.activate(from: .current, options: ...)
    wait briefly until previousApp.isActive or timeout
    if active:
        post ⌘V key down/up
        show no UI unless failure suspected
    else:
        show "Copied — press ⌘V"
```

### Save Flow

```text
User saves session entry
  if entry has session cache blobs:
      BlobStore.copyToSaved(...)
  SavedHistoryStore.insert(...)
  SessionHistoryStore.markSaved(...)
  UI updates saved indicator
```

### Overflow Flow

```text
SessionHistoryStore.add(entry)
  insert newest
  while count > limit:
      victim = oldest entry
      remove victim from session
      if victim not saved:
          delete victim session cache blobs
      if victim saved:
          keep saved SwiftData record and saved blobs
  if first overflow this session:
      publish one banner
```

### Clear Session Flow

```text
User confirms clear session
  stop capture briefly
  SessionHistoryStore.clear()
  BlobStore.deleteAllSessionCacheBlobs()
  reset overflow warning
  resume capture if not paused
```

---

## 12. Paste-Back Strategy

### Default Behavior

Default setting:

```swift
pasteMode = .pasteDirectlyWhenPermitted
```

Meaning:

- The app tries direct paste only if Accessibility is already trusted.
- If Accessibility is not trusted, the app behaves as copy-only.
- The user can choose copy-only permanently.

This avoids surprising permission prompts during the main interaction.

### Paste-Back Is Best Effort

Direct paste cannot be guaranteed.

Known limitations:

- secure text fields may reject paste or synthetic events;
- password fields may behave differently by app;
- remote desktops and VMs may not receive events;
- games and custom UI frameworks may ignore synthetic events;
- Terminal/editor modes may interpret `⌘V` differently;
- the previous app may quit, become inactive, or block activation;
- there is no reliable universal paste-success confirmation.

UX must always leave the selected item on the pasteboard so the user can press `⌘V`.

### Correct Activation API

Use `NSRunningApplication.activate(from:options:)` where available.

Do not call non-existent helper shapes such as `previousApp.activate(from: NSApp)`.

Activation is asynchronous in practice. After requesting activation, poll briefly:

```text
deadline = now + 300ms
while now < deadline:
    if previousApp.isActive { break }
    sleep 20ms
```

Tune with real testing.

### Accessibility Permission

Direct paste via synthetic keyboard event requires Accessibility trust.

Phase 8B behaviour:

- `AXIsProcessTrusted()` is called live at every refresh point — there is
  no cached "isAccessibilityTrusted" property in `UserDefaults` or
  anywhere else. The OS is the only source of truth.
- The Preferences window shows a live diagnostic block (bundle id, app
  path, signing class) and a `tccutil reset Accessibility <bundle-id>`
  "Copy Troubleshooting Command" button. The app does not run the reset
  itself.
- `PasteController` re-checks `AXIsProcessTrusted()` immediately before
  posting `CGEvent`, and uses a context-aware fallback message.
- `Scripts/install-local-qa.sh` installs the app to a stable local path
  (`~/Applications/ClipboardManagerAllInOne.app`) so macOS TCC sees the
  same bundle path between launches; the user can re-sign with
  `LOCAL_CODESIGN_IDENTITY` for further stability.
- `Scripts/dev/reset-accessibility-permission.sh` is the public,
  Apple-supported recovery path. We do not edit `TCC.db` or use sqlite.

Rules:

- Use `AXIsProcessTrusted()` to check current state. **Do not cache.**
- Use `AXIsProcessTrustedWithOptions` with the prompt option only from
  an explicit user action (mode switch, "Request Permission Again",
  first direct paste). Never silently at launch.
- The prompt is asynchronous — the return value does not become `true`
  synchronously. The user must grant in System Settings and may need
  to relaunch.
- The app cannot grant itself Accessibility. Only the user, via System
  Settings, can grant this.
- `Input Monitoring` is not required for any v1 feature.
- After granting Accessibility, an unsigned ad-hoc rebuild may be
  treated as a different binary by macOS TCC. This is documented
  behavior, not an app bug.

### Posting `⌘V`

Implementation concept:

```swift
let source = CGEventSource(stateID: .hidSystemState)
let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)

keyDown?.flags = [.maskCommand]
keyUp?.flags = [.maskCommand]

keyDown?.post(tap: .cghidEventTap)
keyUp?.post(tap: .cghidEventTap)
```

Use one implementation path in `PasteController`; do not scatter CGEvent code through UI.

### Pasteboard Writing

`PasteboardWriter` must recreate all useful representations for an item, not just the preview text.

Examples:

- text item: write `.string`, plus RTF/HTML if captured and appropriate;
- URL item: write `.URL` and string;
- file reference: write file URL type, not just path text;
- image/PDF: write supported binary representation when present;
- unsupported: copy preview text only or disallow paste, depending on representation.

### File Paste Limitations

Finder file copy/paste is not just "a file path string."

V1 supports file references on the pasteboard, but does not promise to preserve:

- Finder cut/move semantics;
- file promises;
- application-private metadata;
- sandbox security-scoped access;
- multi-file operations in every destination app.

### Clipboard Restoration

V1 does not restore the previous clipboard after paste.

Rationale:

- clipboard managers commonly set the clipboard to the selected item;
- restoration introduces races with the target app reading pasteboard contents;
- restoration can break delayed paste consumers.

A future advanced setting can be tested later.

### Multi-Paste

Not in v1.

Rationale:

- requires nonactivating or focus-juggling panel behavior;
- hard to paste into previous app while keeping keyboard focus in the switcher;
- adds failures before the core loop is proven.

---

## 13. Metal Decision

### V1 Decision

Do not use Metal in v1.

Also do not create a placeholder Metal module.

Reasons:

- Quick Switcher is a small text list.
- SwiftUI/AppKit/Core Animation are sufficient.
- No thumbnails in v1.
- Metal adds complexity without user benefit.
- A placeholder renderer creates architecture noise.

### Future Rendering

If a future release adds a large image/PDF grid:

- start with ImageIO and Core Image;
- add Metal only after profiling proves it is needed;
- isolate rendering behind a protocol.

---

## 14. Privacy and Security

### Threat Model

Realistic threats:

1. Sensitive clipboard content accidentally captured.
2. User believes session is memory-only while blobs are on disk.
3. Saved plaintext history exposed by local account compromise or backups.
4. Other software running as the same user reads app storage.
5. App accidentally includes network code or third-party telemetry.
6. Pasteboard access is denied or prompts unexpectedly.
7. Accessibility permission feels too broad.
8. Deleted data remains recoverable through backups, snapshots, or storage behavior.

### Privacy Commitments

V1 commitments:

- No analytics.
- No telemetry.
- No crash-report SDK.
- No remote logging.
- No cloud sync.
- No networking code.
- No third-party runtime dependencies.
- User-controlled pause/exclusions/clear/delete.
- Plain-language privacy explanation.

### Network Claim

Because v1 is outside the Mac App Store and likely non-sandboxed, absence of `com.apple.security.network.client` is not an OS-level guarantee that the process cannot open network connections.

Correct wording:

> The app contains no networking code and no network SDKs. Release builds are audited for network framework usage and tested with a network monitor. If a future sandboxed build is shipped, network entitlements can provide an additional OS-level restriction.

Do not write:

> No network entitlement means no network access.

That is only meaningful for sandboxed apps.

### App Sandbox

V1 distribution is Developer ID outside the Mac App Store.

Decision:

- V1 may be non-sandboxed to reduce friction around paste-back, AppKit integration, and storage.
- Sandbox compatibility should be tested as a separate track.
- Do not claim Mac App Store migration is a packaging-only change.

Mac App Store future work likely includes:

- sandbox entitlement;
- container path changes;
- Accessibility justification;
- paste-back review risk;
- login item review;
- storage migration;
- update strategy changes.

### Pasteboard Privacy

The app reads clipboard contents by design. This must be acknowledged.

Controls:

- pause capture;
- excluded apps;
- text-only capture mode;
- clear current session;
- clear saved history;
- clear all data;
- pasteboard access status;
- avoid transient/concealed marker capture.

### Accessibility Privacy

Accessibility permission gives broad automation capability. The app only uses it for synthetic paste.

Onboarding copy:

> Auto-paste needs Accessibility permission so the app can send `⌘V` to the app you were using. The shortcut and copy-only mode work without it.

### Storage Privacy

Saved history and saved blobs are plaintext.

Session cache blobs, if enabled, are plaintext while present.

Document:

- where data is stored;
- what is temporary;
- what is saved;
- what is backed up;
- what is not securely wiped.

### Notifications

No notification permission in v1.

Use in-app UI.

### Third-Party Dependency Constraint

V1 has no third-party runtime dependencies.

Allowed:

- Apple frameworks;
- Swift standard library;
- system command-line tools in build scripts (`xcodebuild`, `notarytool`, `stapler`, `hdiutil`).

Avoid:

- analytics SDKs;
- crash reporting SDKs;
- networking/updater frameworks;
- third-party database/ORM;
- third-party shortcut recorder control;
- third-party menu bar wrapper.

Build-time scripts may be used only if they do not ship inside the app bundle. Prefer `hdiutil` directly for DMG creation.

---

## 15. Performance Strategy

### Polling

Default interval: 0.5 seconds.

This is acceptable because `changeCount` reads are cheap and content reads are only triggered on change.

Monitor performance metrics:

- CPU while idle;
- CPU while copying rapidly;
- memory after large copies;
- cache size;
- pasteboard read latency;
- switcher open latency.

### Read Budget

Pasteboard content read should have a budget.

Recommended targets:

- common text read: under 20ms;
- switcher open: under 100ms after shortcut;
- large binary cache write: background, no UI block;
- no single pasteboard read should freeze UI.

### Binary Limits

Defaults:

- max binary item: 25 MB;
- max session cache: 250 MB.

When a cap is exceeded:

- store omitted representation;
- show preview explaining size limit;
- do not block UI.

### Search

Session search is over at most 1,000 entries, normally 100. In-memory filtering is enough.

Saved search via SwiftData should use indexed fields. If thousands of saved items become slow, add a v2 search index after profiling.

### UI Rendering

Quick Switcher:

- fixed size;
- lazy row rendering;
- source icons cached in memory;
- no image thumbnails in v1;
- no row-by-row filesystem work in SwiftUI body;
- no synchronous disk reads during list rendering.

### Source App Icons

Resolve icons outside row rendering.

Use a session cache:

```swift
[String: NSImage]
```

Fallback to generic app icon if app bundle cannot be resolved.

### Cleanup

On app launch:

- delete stale session cache directory;
- recreate it;
- calculate saved storage size lazily.

On quit:

- attempt session cache cleanup;
- do not rely exclusively on quit cleanup because crashes happen.

---

## 16. Error Handling and Recovery

### Error Types

Define typed errors:

```swift
enum ClipboardError: Error {
    case pasteboardAccessDenied
    case pasteboardReadFailed
    case unsupportedPasteboardType
    case sourceAppExcluded
    case transientOrConcealed
    case binaryTooLarge
    case sessionCacheLimitExceeded
    case storageWriteFailed
    case accessibilityNotTrusted
    case previousAppUnavailable
    case hotKeyRegistrationFailed
}
```

### User-Facing Recovery

| Problem | User-facing behavior |
|---|---|
| Pasteboard access denied | Show permission status and System Settings guidance. |
| Accessibility denied | Fall back to copy-only. |
| Paste failed | Leave item copied; show "press ⌘V" toast. |
| Hotkey conflict | Keep old shortcut; show error in Preferences. |
| Storage write failed | Show retry in management window. |
| Cache limit exceeded | Omit binary representation and explain. |
| Unsupported type | Store metadata only or skip. |
| Source app excluded | No UI interruption. |

### No Blocking Alerts During Main Loop

The Quick Switcher should not throw modal alerts during search/paste. Use footer messages and toasts.

### Crash Recovery

On launch:

1. Delete stale session cache blobs.
2. Load saved history.
3. Start with empty session.
4. Resume monitoring only after onboarding/permissions state is known.

No session restoration in v1.

---

## 17. Testing Strategy

### Required Spikes Before Main Implementation

1. Pasteboard access behavior on macOS 15.4+:
   - allowed;
   - ask;
   - denied;
   - System Settings changes.
2. Direct paste reliability:
   - TextEdit;
   - Notes;
   - Safari;
   - Chrome;
   - Xcode;
   - Terminal;
   - Slack/Discord/Electron app;
   - fullscreen app;
   - second display.
3. Quick Switcher panel:
   - keyboard focus;
   - Escape;
   - deactivation;
   - fullscreen Spaces;
   - no Dock icon.
4. Carbon hotkey:
   - default preset;
   - alternative presets;
   - keyboard layouts;
   - conflict behavior.
5. Cache blob cleanup:
   - normal quit;
   - crash/relaunch;
   - clear session;
   - overflow eviction.

### Unit Tests

- `ClipboardNormalizer`
- content hash generation
- representation selection
- omission reasons
- overflow policy
- settings encoding/decoding
- shortcut validation
- exclusion matching
- source resolution priority
- storage path construction

### Integration Tests / Manual Test Matrix

Pasteboard capture:

- plain text;
- URL from browser;
- rich text from TextEdit/Pages;
- HTML from browser;
- image screenshot;
- PDF;
- file copy in Finder;
- multiple files;
- password manager transient/concealed content;
- Universal Clipboard marker if observable;
- unsupported custom type.

Permissions:

- Accessibility not granted;
- Accessibility granted;
- pasteboard access denied;
- launch at login enabled/disabled;
- no Input Monitoring prompts.

Storage:

- saved item persists after restart;
- session item disappears after quit;
- session cache excluded from backup;
- saved blobs preserved;
- clear all data removes saved blobs and SwiftData records;
- no stale cache after crash.

Performance:

- 100 rapid copies;
- 1,000 max entries in debug build;
- large image over cap;
- 250MB cache cap;
- switcher open latency.

UI:

- light/dark;
- reduced motion;
- VoiceOver;
- keyboard-only;
- fullscreen Spaces;
- multiple displays;
- different display scale factors.

Distribution:

- Developer ID signed;
- hardened runtime enabled;
- notarized;
- stapled DMG;
- Gatekeeper first launch;
- no updater/network SDK;
- network monitor confirms no outbound attempts during smoke test.

### Do Not Skip

The following are release blockers:

- pasteboard denied state loops or repeated prompts;
- direct paste breaking copy-only fallback;
- session cache blobs stored under Application Support;
- saved items preventing session eviction;
- Quick Switcher unable to type/search reliably;
- false privacy text;
- any networking/analytics dependency;
- arbitrary shortcut recorder without keyboard-layout tests.

---

## 18. Build Phases

### Phase 0 — Proof Spikes

Build throwaway prototypes for:

- pasteboard access behavior;
- Carbon hotkey;
- panel focus/fullscreen behavior;
- direct paste into target apps;
- session cache blob cleanup.

Do not build product UI until these pass.

### Phase 1 — App Shell

- AppKit lifecycle.
- `AppCoordinator`.
- `NSStatusItem`.
- Preferences window shell.
- Onboarding shell.
- Settings persistence.
- Launch at login wrapper.

### Phase 2 — Clipboard Monitor

- `changeCount` polling.
- debounce.
- access state.
- marker inspection.
- exclusion handling.
- source snapshot.
- supported text/URL capture.

### Phase 3 — Session Store and Quick Switcher

- in-memory session store;
- overflow policy;
- Quick Switcher UI;
- search;
- keyboard navigation;
- copy-only paste.

### Phase 4 — Paste-Back

- Accessibility state UI;
- `PasteController`;
- activation/poll/wait logic;
- CGEvent `⌘V`;
- fallback to copy-only;
- manual app test matrix.

### Phase 5 — Storage and Saved History

- SwiftData saved records;
- `BlobStore`;
- saved management window;
- clear/delete flows;
- storage usage UI.

### Phase 6 — Binary Capture Optional Mode

Only after text/URL flow is stable:

- image/PDF/PDF capture under size caps;
- cache blobs;
- saved blob copy;
- cache cleanup;
- storage privacy UI.

### Phase 7 — Polish and Release

- VoiceOver;
- light/dark;
- reduced motion;
- performance;
- notarization;
- DMG;
- privacy copy audit;
- network audit.

---

## 19. Distribution Plan

### Developer ID

V1 ships outside the Mac App Store.

Requirements:

- Developer ID Application certificate;
- hardened runtime;
- notarization via `notarytool`;
- staple app/DMG;
- DMG created with `hdiutil`;
- manual download/update.

### Hardened Runtime

Enable hardened runtime.

Do not add unnecessary entitlements.

Accessibility is not an entitlement; it is a runtime TCC trust state.

### Entitlements

For non-sandboxed Developer ID v1:

- no App Sandbox entitlement unless explicitly testing sandbox track;
- no network entitlements;
- no Apple Events automation entitlement;
- no Contacts/Calendar/Photos/etc.;
- no audio/camera/location.

Important: no network entitlement in a non-sandboxed build does not prove the app cannot network. The proof is code audit, dependency audit, and runtime network monitoring.

### DMG

Use `hdiutil` directly for strict no-third-party compliance.

Optional build-time helper scripts are acceptable only if they do not ship in the app and are reviewed. Prefer native tooling.

### Software Updates

No automatic updates in v1.

Show version in About window.

Future Sparkle integration is a v2 product decision, not v1 architecture.

### Mac App Store Future

Do not promise Mac App Store support without architectural changes.

Expected work:

- enable sandbox;
- migrate or duplicate storage into sandbox container;
- review Accessibility justification;
- test paste-back under sandbox;
- evaluate App Review risk;
- update privacy disclosures;
- remove any non-compliant behavior.

---

## 19.5. Phase 6 Status — Implemented

### Phase 6: Explicit Saved History with SwiftData

**Status: COMPLETE.** Implemented as described with the following decisions:

1. SwiftData model `SavedHistoryEntry` — text-only (no blob, rich text, or image fields).
2. Explicit save only — no clipboard capture writes to the persistent store automatically.
3. Saved entries stored under `~/Library/Application Support/com.local.clipboard-manager-all-in-one/SavedHistory.store`.
4. Saved session rows are NOT protected from session eviction — the on-disk record persists, but the in-memory session row can be evicted like any other.
5. Quick Switcher remains session-first. Saved items are NOT merged into the session list. When search has no session results, a "Search Saved History..." link is shown.
6. Saved History window supports search, copy, paste (when allowed), delete individual items, and clear-all with confirmation.
7. Storage size cap and launch-at-login are deferred to Phase 6.5 / Phase 7.

Out of scope for Phase 6:
- Image/PDF/blob capture (Phase 7+).
- Rich text/HTML/URL capture (Phase 7+).
- Multi-paste mode.
- Shortcut recorder.
- Full preferences window.
- iCloud sync.

---

## 19.6. Next Recommended Phase

Phase 7.5: manual QA + signing/notarization prep, or Phase 8: shortcut
customization if QA is strong. Launch at login and lightweight Preferences
are now implemented (Phase 7).

---

## 19.7. Phase 7 Status — Implemented

### Phase 7: Preferences Window and Launch at Login

**Status: COMPLETE.** Implemented as described with the following decisions:

1. `LoginItemManager` wraps `SMAppService.mainApp` (macOS 13+). The legacy
   `SMLoginItemSetEnabled` API is not used.
2. Launch at Login is opt-in and off by default. It is never enabled
   automatically — not on first launch, not after Clear All Data.
3. `SMAppService` is the source of truth for the actual status. The
   `SettingsManager.launchAtLoginDesired` UserDefaults key mirrors the user's
   intent but is never displayed in place of the real status.
4. If registration fails (e.g. unsigned executable not recognized by macOS),
   `LoginItemError.registrationFailed` carries a user-facing message shown
   inline in Preferences. The app never crashes.
5. The Preferences window is a single scrolling SwiftUI view hosted in an
   `NSWindow`, with five sections: General, Capture, Paste, Saved History,
   Privacy. It exposes settings that already exist — it adds no new product
   areas.
6. All destructive actions (clear session / saved / all-data) from Preferences
   route through `AppCoordinator` via an `AppPreferencesActions` bridge. No
   destructive logic is duplicated in the Preferences view.
7. Accessibility is never requested on launch or just from opening Preferences.
   The AX prompt fires only when the user explicitly switches to Automatic
   Paste or clicks "Enable Automatic Paste…".
8. `resetAllSettings()` now also resets `savedHistoryWarningItemCount` (previously
   omitted) and `launchAtLoginDesired`. It does not unregister the login item —
   that stays consistent with `SMAppService` as source of truth.

Out of scope for Phase 7:
- Shortcut recorder (shortcut remains hardcoded to Cmd+Shift+V).
- Collections, tags, favorites, iCloud sync.
- Image / PDF / blob / rich text capture.
- Signing / notarization / DMG packaging.
- Full app-management UI beyond Saved History and Preferences.

---

## 20. Open Questions

### 1. App Name and Bundle Identifier

Choose before implementation. Storage paths and launch item identity depend on it.

### 2. Sandbox Track

Should v1 be non-sandboxed only, or should a sandboxed experimental build be maintained in parallel?

Recommendation: non-sandboxed Developer ID v1; sandbox spike after paste-back is stable.

### 3. Default Capture Mode

Recommendation: Text + URLs default. Offer All Supported during onboarding.

Decision required because it affects privacy promise and storage implementation.

### 4. Shortcut Presets

Confirm final v1 presets.

Recommendation: `⌘⇧V`, `⌘⌥V`, `⌃⌥V`, `⌘⇧Space`.

### 5. Intel Support

macOS 15 supports Intel Macs. Recommendation: Universal Binary unless there is a strong reason not to.

### 6. Clipboard Restoration

Not in v1. Decide whether to reserve settings/UI language for a v2 advanced option.

### 7. Saved History Search Scale

SwiftData should be enough for v1. Decide at what saved-item count performance testing should trigger an index redesign.

### 8. Binary Capture Timing

Should image/PDF capture be included in initial v1, or shipped as v1.1?

Recommendation: text/URL v1 first, then binary capture once privacy/cache behavior is proven.

### 9. Full App Dock Icon

Recommendation: no Dock icon switching in v1. Revisit after management window behavior is stable.

### 10. App Exclusion Defaults

Recommendation: no default excluded apps, but strongly suggest password managers during onboarding.

Alternative: ship a user-visible suggested exclusion list, disabled until user confirms.

---

## 21. Implementation Guardrails

### Do Not Implement

- Plain `Shift+V`.
- `CGEventTap` for shortcut capture.
- Multi-paste in v1.
- `.nonactivatingPanel` as a hard requirement for v1.
- Unknown raw UTI capture by default.
- Temp session blobs under Application Support.
- `NSUserNotification`.
- `.menuBarExtra` and custom `NSStatusItem` at the same time.
- Empty future directories or v2 SwiftData models.
- Third-party runtime SDKs.
- Network/update/crash-report code.
- Claims that non-sandboxed entitlements prevent networking.
- Claims that deleting files is secure deletion.
- Claims that direct paste is guaranteed.

### Must Implement

- Pasteboard access state handling.
- Accessibility state handling.
- Copy-only fallback.
- Source app snapshot before debounce.
- Exclusion before full content read where possible.
- Transient/concealed marker respect.
- Session cache cleanup on launch.
- Backup exclusion for session cache.
- Hard storage caps for binary capture.
- Saved session rows can be evicted without deleting saved records.
- In-app permission/privacy status.
- Network/dependency audit before release.
- Manual app matrix for paste-back.

### Source API Notes

These Apple APIs/concepts are central to the implementation and should be verified against current docs during development:

- `NSPasteboard.general`
- `NSPasteboard.changeCount`
- `NSPasteboard.accessBehavior` and `NSPasteboard.AccessBehavior` on macOS 15.4+
- `NSPasteboard.PasteboardType`
- `NSRunningApplication.activate(from:options:)`
- `AXIsProcessTrusted()`
- `AXIsProcessTrustedWithOptions(_:)`
- `CGEvent(keyboardEventSource:virtualKey:keyDown:)`
- `CGEvent.post(tap:)`
- `SMAppService.mainApp`
- `LSUIElement`

Reference links:

- https://developer.apple.com/documentation/appkit/nspasteboard
- https://developer.apple.com/documentation/appkit/nspasteboard/accessbehavior-86972
- https://developer.apple.com/documentation/appkit/nsrunningapplication
- https://developer.apple.com/documentation/applicationservices/1460720-axisprocesstrusted
- https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions
- https://developer.apple.com/documentation/servicemanagement/smappservice
- https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp

---

## Phase 11 Summary

Phase 11 is a distribution-hardening phase. It does NOT add new clipboard
capture types (no image, PDF, blob). It makes the existing app ready for real
signed alpha distribution outside the Mac App Store.

### What changed

1. **Version/build-number management** — `version-info.sh` reads CFBundleShortVersionString,
   CFBundleVersion, git commit, and dirty/clean state. `build-app.sh` auto-sets
   CFBundleVersion from `git rev-list --count HEAD`.

2. **Release manifest** — `create-signed-release.sh` generates `Release/manifest.json`
   with all metadata (app name, bundle ID, version, build, git commit, dirty state,
   build date, DMG path, DMG SHA-256, signing identity, notarization status, staple
   status, entitlements summary, minimum macOS version). `Release/manifest.example.json`
   documents the format.

3. **Signing script hardened** — `sign-app.sh` accepts explicit app path argument.
   Post-sign audit checks: get-task-allow absent, no network entitlements, hardened
   runtime enabled, authority is Developer ID Application, secure timestamp present.
   Recovery instructions printed on any failure.

4. **DMG script hardened** — SHA-256 checksum companion file (`.dmg.sha256`).
   Versioned filename `ClipboardManagerAllInOne-<version>-<build>.dmg`. Signed app
   detection warning (tells user if the app is ad-hoc/unsigned).

5. **Notarization script hardened** — notarytool exit code checking. Clear pass/fail
   output. Log retrieval instructions printed on failure. Does NOT use altool.

6. **Staple-and-verify script hardened** — trap cleanup ensures DMG always unmounts.
   Structured pass/fail summary. App-in-DMG spctl and codesign verification.

7. **End-to-end release script** — `create-signed-release.sh` runs the full flow:
   test→build→sign→DMG→notarize→staple→manifest. Credential-gated: stops without
   Developer ID cert; allows signed-only DMG with `ALLOW_UNNOTARIZED_ALPHA=1`;
   never silently produces an unsigned release-looking artifact.

8. **Verify-release.sh hardened** — `--app`/`--dmg` argument support. DMG verification
   (mount with trap, codesign+spctl checks on app inside DMG, DMG checksum). Strict
   mode (`RELEASE_STRICT=1`) requires Developer ID, hardened runtime, secure timestamp,
   no get-task-allow, no network entitlements, spctl assessment. Local mode
   (`RELEASE_STRICT=0`) allows ad-hoc/unsigned.

9. **Documentation** — README updated with alpha status, build/distribution instructions,
   uninstall steps. Release/README updated with prerequisites, credential setup guide,
   full release flow, version info, credential-gated behavior table. ARCHITECTURE.md
   updated to reflect Phase 11 completion. TESTING.md updated with release script
   verification section.

10. **Signed alpha QA template** — `QA/Manual-QA-Phase-11-Signed-Alpha.md` with 22 test
    sections covering DMG open, drag to Applications, Gatekeeper, menu bar, onboarding,
    capture, Quick Switcher, shortcut customization, Copy Only, Automatic Paste,
    Launch at Login, Saved History, Clear All Data, URL, file reference, rich text,
    HTML, app exclusions, reboot, upgrade, and uninstall — all with steps/expected/
    actual/result/notes fields.

### What did NOT change

- No new clipboard capture types (no image, PDF, blob).
- No auto-update (no Sparkle).
- No analytics or crash reporting.
- No iCloud sync or networking.
- No third-party runtime dependencies.
- Local ad-hoc development builds still work.
- All 488 tests still pass.
- No Mac App Store readiness — the app is not sandboxed.
- No actual notarization has been performed — scripts are credential-gated and
  complete, but require real Apple Developer credentials to execute.

## Final Assessment

The app is buildable, but only with the revised assumptions in this document.

Go for a focused v1 prototype if the Phase 0 spikes pass.

No-go if any of these remain unresolved:

- pasteboard access prompts/denials are not handled;
- Quick Switcher cannot reliably accept keyboard input;
- copy-only fallback is not first-class;
- direct paste is described as guaranteed;
- temporary blobs are stored in Application Support;
- session overflow protects saved rows from session eviction;
- privacy text overstates network or storage guarantees.

---

## Phase 8C Summary

Phase 8C adds reliable shortcut customization without extra permissions.
The global Quick Switcher shortcut is no longer hardcoded to Cmd+Shift+V;
users can change it from Preferences.

### What changed

1. **`ShortcutDefinition`** — new model (Codable, Equatable, Sendable) with
   Carbon key code, Carbon modifier mask, and a user-facing display string.
   Default remains Cmd+Shift+V.
2. **`ShortcutDisplayFormatter`** — produces readable shortcut symbols in
   macOS-conventional order (⌘⇧⌥⌃). Supports letters, numbers, Space,
   Return, Escape, Tab, Delete, arrows, and F-keys. Unknown key codes
   are shown as "Key <code>".
3. **`ShortcutValidator`** — structured validation returning `.valid`,
   `.warning(String)`, or `.invalid(String)`. Blocks Shift+V, Cmd+V,
   Cmd+Q, Cmd+W, Cmd+Tab, Cmd+Space. Warns on Cmd+Shift+V (Paste and
   Match Style conflict).
4. **`SettingsManager.globalShortcut`** — JSON-persisted via UserDefaults.
   Corrupted data falls back to default. `resetAllSettings()` clears the
   shortcut (restores default).
5. **`ShortcutManager.register(_:)`** — now accepts a `ShortcutDefinition`
   parameter. Unregisters old hotkey before registering new one.
   `currentShortcut` tracks the last successfully registered shortcut.
6. **`AppCoordinator.updateGlobalShortcut(_:)`** — validates, registers via
   Carbon, persists on success, and rolls back on failure.
7. **`ShortcutRecorderView`** — native AppKit NSViewRepresentable wrapping
   a custom NSTextField subclass. Captures key-down events locally while
   the view is first responder. Escape cancels, Delete/Backspace resets
   to default. Does NOT globally intercept keys, does NOT use CGEventTap,
   does NOT require Input Monitoring.
8. **Preferences → General** — new "Open Clipboard History" section with
   the shortcut recorder and "Reset to Default" button. Inline errors
   for invalid shortcuts, inline warnings for conflicts.
9. **Menu bar label** — dynamically updates to show the current shortcut.
   Uses `resolveKeyEquivalent` and `resolveModifierMask` to extract the
   key character and modifier flags from the display string.
10. **235 tests pass** — 36 new ShortcutCustomizationTests covering the
    model, formatter, validator, persistence, and view-model integration.

### What did NOT change

- Copy Only remains the default paste mode.
- Automatic Paste remains opt-in, requires Accessibility, falls back to
  copy-only when trust is missing.
- Current session remains memory-only.
- Saved history remains explicit opt-in.
- No image, PDF, blob, or rich text capture.
- No iCloud sync, networking, analytics, crash reporting, Sparkle,
  Metal, or DMG/notarization changes.
- Accessibility status checks (Phase 8B) are unchanged — the diagnostic
  snapshot, `tccutil reset` button, and live trust refresh points all
  remain exactly as they were.

### Why no CGEventTap

CGEventTap would require Input Monitoring permission, which is a
heavyweight permission that many users are reluctant to grant for a
clipboard manager. The Carbon RegisterEventHotKey API does not require
any special permission. The shortcut recorder captures keys locally
inside Preferences only — it does not intercept keys globally.

### Next recommended phase

Two candidates:

1. **Phase 8D: alpha QA fixes** — if manual QA for Phase 8C surfaces
   bugs, those take priority over new features.
2. **Phase 9: URL/file/rich text capture planning** — only after all
   Phase 8C QA is clean.

---

## Phase 7.5 Summary

Phase 7.5 added no user-facing features. It made the existing app testable and
distributable outside the Mac App Store:

- Release scripts added (`Scripts/release/`): build, sign, DMG, notarize, staple, verify
- Hardened Runtime entitlements file added (`Resources/Entitlements.plist`) — minimal
- Manual QA results template added (`QA/Manual-QA-Phase-7.5.md`) — 18 test sections
- Local unsigned builds remain unchanged and fully functional
- No new runtime dependencies, no networking, no analytics, no auto-update

Important status notes:
- The app is **not yet notarized**. Notarization scripts exist but have not been
  run with real Apple Developer credentials.
- The app has **not been verified through Gatekeeper** with a signed artifact.
  The `spctl --assess` path has not been exercised end-to-end.
- The app is **not Mac App Store ready** — no sandbox, no App Store entitlements.
- **No Sparkle or auto-update** is present.

### Next recommended phase

Two candidates, chosen based on urgency:

1. **Phase 8: shortcut customization** — let users rebind the global hotkey.
   Currently Cmd+Shift+V is hardcoded and may conflict with other apps.

2. **Phase 8: alpha QA fixes** — if manual QA (using the Phase 7.5 template)
   surfaces bugs, those take priority over new features.

---

*End of ARCHITECTURE.md — revised v1.1*

---

## Phase 8A Summary

Phase 8A is a Quick Switcher interaction polish + correctness phase.
No new product area is added. The only user-visible behavior change is
the fix for the QA-reported "clicking the star in Automatic Paste mode
also pastes the item" bug, plus clearer footer hints and a right-click
context menu.

### What changed

1. **Row click target separation.** The row body and the star are now
   sibling `Button` views, not nested. The row body button has
   `.buttonStyle(.plain)` + `.contentShape(Rectangle())` and dispatches
   the primary action (copy or direct paste). The star is a separate
   `Button` with a 32x32 hit area, sibling to the primary button, and
   dispatches only the save toggle.
2. **No more parent `.onTapGesture`.** The previous implementation
   attached `.onTapGesture` to the row container, which fired on the
   entire row rectangle including on top of the star button. That is
   what caused the "star click also pastes" behavior. The new
   implementation has no row-level tap gesture — only the two buttons.
3. **`QuickSwitcherRowAction` enum.** A new first-class model with
   `.performPrimary`, `.toggleSaved`, `.removeSaved`, and
   `.deleteFromSession` cases. Primary and save are wired to
   independent callbacks in `AppCoordinator`, so a save toggle can
   never be unified with a primary action by accident. The enum
   carries a `feedbackMessage` for the UI.
4. **Footer hints are now explicit.** Three different hints per
   `(pasteMode, accessibilityTrusted)` combination:
   - Copy Only: `Click item to copy \u{2022} Click star to save \u{2022} \u{2318}S saves selected`
   - Automatic Paste + Accessibility: `Click item to paste \u{2022} Click star to save \u{2022} \u{2318}S saves selected`
   - Automatic Paste without Accessibility: `Click item to copy \u{2014} Accessibility needed for automatic paste \u{2022} Click star to save`
5. **Context menu.** Right-click a row body to get Copy/Paste, Save/Remove
   from Saved, Delete from Current Session. Right-click the star to get
   a smaller Save/Remove menu. Save/Remove from Saved in the context
   menu never triggers a primary action.
6. **Accessibility labels and hints.** The row body and the star each
   have their own label + hint. VoiceOver users can activate them
   independently. The labels change based on mode and saved state.
7. **Transient feedback in the footer.** "Saved" / "Removed from Saved"
   briefly replaces the item count in the footer for ~1.5s. The panel
   does not close and the cursor does not move.

### What did NOT change

- Saved history remains explicit opt-in.
- Current session remains memory-only.
- Copy Only remains the default paste mode.
- Automatic Paste remains opt-in, requires Accessibility, falls back
  to copy-only when trust is missing.
- The global shortcut remains Cmd+Shift+V — no shortcut recorder was
  added in Phase 8A.
- No image, PDF, blob, or rich text capture.
- No iCloud sync, networking, analytics, crash reporting, Sparkle,
  Metal, or DMG/notarization changes.

### Why the previous code was buggy

The previous `QuickSwitcherView` wrapped each row in
`.contentShape(Rectangle())` + `.onTapGesture { onSelect(entry) }`,
and the star `Button` sat inside that row. SwiftUI's `onTapGesture`
fires for taps anywhere inside the row's hit area, including on top
of the inner `Button`. The button consumed the tap for its own
action, but the parent tap gesture ALSO fired on the same event.
In Automatic Paste mode this meant both `onStarTap` AND `onSelect`
ran — `onSelect` triggered a direct paste into the previous app.

The fix removes the parent tap gesture entirely and turns the row
body into its own button. The star is a sibling button with an
explicit, separate hit area. The two buttons cannot be unified by
a single click because they are separate controls.

### What Phase 8A proves

- A SwiftUI row can have multiple click targets (primary + auxiliary)
  with no risk of accidental gesture propagation, as long as there is
  no parent tap gesture covering both.
- Save toggles can be wired as first-class independent actions via a
  small enum, without coupling them to the primary action.
- The footer hint and primary action label can be made mode + AX
  aware, and the values can be unit-tested as pure functions of
  `(pasteMode, axTrusted)`.

### Next recommended phase

Two candidates, in order of impact:

1. **Phase 8B: shortcut customization** — let users rebind the global
   hotkey, since Cmd+Shift+V may conflict with other apps. Phase 8A
   deliberately deferred this to keep the row-action fix isolated.
2. **Phase 8B: additional alpha QA fixes** — if running the Phase 8A
   manual QA template surfaces more issues, those take priority over
   new features.

The app is ready for Phase 8B. The row-action architecture supports
adding a configurable shortcut without touching the row layout — the
shortcut is wired entirely in `ShortcutManager` and `AppCoordinator`.

---

*End of ARCHITECTURE.md — Phase 8A*
