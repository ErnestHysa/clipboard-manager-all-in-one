# Repository Truth Audit & Phase 18 Proposal

**Date:** June 22, 2026
**Audited branch:** `main` (commit `00645e6`)
**Working branch:** `fix/roadmap-alignment`
**Auditor:** Automated repository truth audit

---

## 1. Actual Repository State

### 1.1 Implemented Features (confirmed by source audit)

**Capture (7 types, priority-ordered):**
| # | Kind | Source | Storage | Grade |
|---|---|---|---|---|
| 1 | Plain text | `public.utf8-plain-text`, `.string` | memory + SwiftData | Production |
| 2 | URL | `.URL`, http(s) text detection | memory + SwiftData | Production |
| 3 | File reference | `.fileURL` (Finder copy) | path strings only | Production |
| 4 | Rich text (RTF) | `.rtf` | memory + SwiftData, 1 MB cap | Production |
| 5 | HTML | `.html` | memory + SwiftData, 1 MB cap | Production |
| 6 | Image | TIFF/PNG/JPEG | memory + blob files, 10 MB session / 25 MB saved | Production |
| 7 | PDF | `com.adobe.pdf`, `public.pdf` | memory + blob files, 25 MB cap | Production |

**Persistence:**
- SwiftData (`SavedHistoryEntry` @Model) for saved metadata.
- File-based blob storage under `~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/`.
- Session history is memory-only by design.
- Corrupt-store recovery via backup-and-recreate.

**UI/UX:**
- AppDelegate-based AppKit lifecycle (`Main.swift`) with SwiftUI hosted content.
- Borderless floating HUD panel (Quick Switcher), positioned near cursor, clamped to screen.
- Five windows: status item menu, floating panel, Preferences, Onboarding/Privacy, Excluded Apps, Saved History.
- Onboarding with privacy acknowledgement gate.
- Empty states for all surfaces.

**App lifecycle:**
- Carbon `RegisterEventHotKey` global shortcut (default Cmd+Shift+V).
- Accessibility permission flow with live re-reads on activation.
- Paste-back via `CGEvent` Cmd+V synthesis with self-write suppression.
- Launch-at-login via `SMAppService` (intent mirrored in UserDefaults).
- Storage dashboard, blob integrity audit, orphan cleanup, missing-blob handling.

**Pipeline:**
- `build-release.sh` → `build-app.sh` → staging.
- `make-dmg.sh` (UDZO compressed, SHA-256 checksum).
- `sign-app.sh`, `notarize-dmg.sh`, `staple-and-verify.sh`.
- `verify-release.sh` with `RELEASE_STRICT` modes.
- Ad-hoc codesign step seals the bundle.

**Test coverage:** 802 tests across 38 files (pre-audit).

### 1.2 Brittle / Shallow Implementations (QA hardening candidates)

**FIXED in this audit (on `fix/roadmap-alignment`):**
- 🔴 **Inverted PDF search predicate** — `SavedHistoryStore.swift:429` and `SavedHistoryView.swift:72` both used `"pdf".contains(lower)`, which matched every PDF for any query that is a substring of "pdf" (e.g. "p") and never matched a real "pdf" search inside a longer query. **Fixed to `lower.contains("pdf")`; locked by 6 new regression tests in `PDFKeywordSearchTests.swift`.**

**Outstanding tech debt (deferred to Phase 18+, with file:line):**

| Severity | Issue | Location |
|---|---|---|
| High | `fetchAll` cap of 500 silently shared by `search()` and `BlobIntegrityAuditor` — users >500 saved items get incomplete search results and incomplete orphan detection. | `SavedHistoryStore.swift:403,410` |
| High | Two parallel search filter implementations (session `SearchService` vs history `SavedHistoryStore.search` + `SavedHistoryView.filtered`) — the PDF bug existed in *two* places because of this duplication. | `SearchService.swift`, `SavedHistoryStore.swift:417`, `SavedHistoryView.swift:61` |
| Medium | `BlobStorageManager` is `@MainActor` but performs blocking file I/O (`Data.write`, directory enumeration) — UI latency risk for large blobs. | `BlobStorageManager.swift:54` |
| Medium | Non-transactional blob+thumbnail+DB insert — if thumbnail write or `context.save()` fails after the primary blob is written, the blob file leaks with no rollback. | `BlobStorageManager.swift:96,103,139,146`; `SavedHistoryStore.swift:216-223,256-261` |
| Medium | `deleteAllBlobs()` removes the `Blobs/` directory but cannot clear `blobRelativePath`/`thumbnailRelativePath` on SwiftData rows → every saved image/PDF becomes a dangling reference. | `BlobStorageManager.swift:202-206` |
| Medium | Multi-item entries collapse to `items.first` — `ClipboardEntry` documents that one copy can produce multiple items, but only the first is persisted. | `SavedHistoryStore.swift:153` |
| Medium | Deduplication only checks the single most-recent entry (documented MVP). Same content captured earlier but not at the top is re-captured. | `DeduplicationEngine.swift:7-13` |
| Low | Dead code: `ActiveApplicationTracker.handleActivation` (unreachable); `BlobIntegrityAuditor` thumbnail-existence loop discards its result; `PasteboardDiagnostics` `.image` arm unreachable. | `ActiveApplicationTracker.swift:62`; `BlobIntegrityAuditor.swift:146-149`; `PasteboardDiagnostics.swift:309-324` |
| Low | Force-unwraps guarded by init ordering: `AppCoordinator.sessionStore!`, `savedStore!`, `monitor!`; `MenuBarController.statusItem!`. | `AppCoordinator.swift:15-16,303`; `MenuBarController.swift:9` |
| Low | No `VersionedSchema` / `SchemaMigrationPlan` — relies entirely on SwiftData lightweight migration; every post-launch field is `Optional` to compensate. | `SavedHistoryStore.swift:62`; `SavedHistoryEntry.swift:30-34` |
| Low | `mostRecentEntry` retains full image/PDF bytes (up to 25 MB) for the monitor's lifetime. | `ClipboardMonitor.swift:58` |
| Low | Value types `BlobIntegrityReport`, `BlobCleanupResult`, `StorageStatus`, `StorageBreakdownSnapshot` are not declared `Sendable` despite crossing actor boundaries in future use. | `BlobIntegrityAuditor.swift:5-35`; `StorageInspector.swift:15-60` |
| Low | Clear All Data does not unregister Launch-at-Login — Preferences toggle shows stale "Enabled" until re-toggled. | `AppCoordinator.swift:787-831` |
| Low | Duplicated paste-back logic between `PasteController` and `SavedHistoryWindowController.pasteEntry`. | `PasteController.swift:78-152`; `SavedHistoryWindowController.swift:166-209` |

### 1.3 What is NOT implemented (deferred, per docs)
Arbitrary blob capture, HEIC/GIF/BMP, OCR, full image viewer, EXIF, file contents, webpage title fetch, collections/tags/favorites, iCloud sync, networking/analytics/crash reporting, Sparkle auto-update, Mac App Store build, sandboxing.

---

## 2. Phase 18 Proposal

**Phase Title:** Search Hardening & Multi-Tier Find
**Objective:** Retire the highest-severity latent bug found in the audit, unify the two divergent search implementations, decouple search from the 500-row fetch cap, and add an opt-in token index for large histories — with zero new capture formats, zero new permissions, and zero persistence schema breaks.

**Full design spec:** [`Docs/Phase-18-Search-Hardening-Design.md`](../Docs/Phase-18-Search-Hardening-Design.md)

**Technical scope (summary):**
- `ClipboardMonitor`: no changes.
- `SwiftData` / `SavedHistoryStore`: replace `fetchAll().filter` with `FetchDescriptor` predicate pushdown (`localizedStandardContains`); decouple integrity audit onto its own unbounded enumeration.
- `SearchService`: promote to the single search entry point shared by session + history; centralize the kind-keyword predicate into a data-driven table so it can never diverge again.
- `SearchIndex` (new): lazily-built in-memory `[token: Set<UUID>]` cache, threshold-gated at >1000 rows, invalidated on save/delete/clear, never persisted.
- UI: Saved History search bar unchanged externally; Quick Switcher no-results "Search Saved History…" hint becomes a tappable row that pre-seeds the query.

**Sub-phases:** 18A centralization → 18B predicate pushdown → 18C unified service → 18D token index → 18E UX polish. Each independently shippable.

---

## 3. Mandatory Stability Check

See Final Report §3 for live results. All three pipeline scripts must exit 0:
- `./Scripts/release/build-release.sh` (runs `swift test` + builds the `.app`)
- `./Scripts/release/make-dmg.sh`
- `./Scripts/release/verify-release.sh`

---

## 4. Repository State

- Current branch: `fix/roadmap-alignment` (forked from `main` @ `00645e6`)
- Audit artifacts on this branch:
  - `QA/Repository-Truth-Audit-2026-06-22.md` (this file)
  - `Docs/Phase-18-Search-Hardening-Design.md` (design spec)
  - `Tests/ClipboardManagerAllInOneTests/PDFKeywordSearchTests.swift` (regression tests)
  - Source fixes: `SavedHistoryStore.swift`, `SavedHistoryView.swift`

---

**End of audit.**
