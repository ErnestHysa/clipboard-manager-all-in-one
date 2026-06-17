# Alpha 0.4.0 — Storage Management and Blob Maintenance

**Release:** Alpha 0.4.0 (Phase 15)
**Status:** Local build verified, all 752 tests passing.
**Signing:** Ad-hoc (Developer ID credentials needed for signed release).

## What's New

### Storage Dashboard (Preferences)
A new **Storage** section in Preferences shows a detailed breakdown of saved history:

- **Item counts by kind:** text-like (plain text, URL, file reference, rich text, HTML), images, PDFs
- **Size breakdown:** metadata store, image blobs, PDF blobs, thumbnails, orphan blobs, total on disk
- **Warnings:** blob storage exceeds 250 MB (warning) or 1 GB (critical), orphan blobs detected, missing blobs detected
- **Actions:** Refresh Storage, Reveal Storage in Finder, Copy Diagnostic Report, Clean Up Orphan Blobs

### Blob Integrity Audit
The app now compares SwiftData saved records against files in the Blobs/ directory:

- **Missing blobs:** Saved records whose backing blob files don't exist
- **Orphan blobs:** Blob files not referenced by any saved record
- **Invalid paths:** Relative paths containing path traversal characters (rejected)
- No file contents are inspected — only names and sizes

### Orphan Blob Cleanup
Orphan blob files (from failed deletes or manual interventions) can be cleaned up with one click from Preferences. A confirmation alert shows the count and size before deletion. Only unreferenced files inside the Blobs/ directory are deleted — referenced blobs are never touched.

### Missing Blob Handling
Saved History now clearly shows when an image or PDF blob file is missing:
- "Image — Missing file" or "PDF — Missing file" display
- Copy/Paste buttons disabled for missing blob entries
- Delete still works (removes the metadata record)
- Preferences reflects missing blob count

### Storage Diagnostic Report
A copyable diagnostic report is available from Preferences. Click **Copy Diagnostic Report** to copy a text report to the clipboard containing:
- App version and build number
- Storage paths
- Item counts by kind
- Size breakdown
- Blob integrity (missing/orphan counts)
- Warning status
- Privacy notes (no secure deletion, no file contents included)

### Saved History Footer
The Saved History window footer now shows total storage and, when images/PDFs are saved, the blob storage size (e.g. "3 saved items • 1.2 MB on disk including 850 KB images/PDFs").

### Configurable Storage Warnings
Storage warning thresholds are configurable via SettingsManager (UserDefaults):
- `savedBlobWarningBytes` — defaults to 250 MB
- `savedBlobCriticalBytes` — defaults to 1 GB
- Warnings are advisory only — no automatic deletion occurs

## What Was NOT Changed

- **No new capture formats.** HEIC, GIF, BMP, and arbitrary blob capture remain deferred.
- **No OCR, no image analysis, no PDF text extraction.**
- **No automatic deletion of user data.**
- **No secure deletion claim.**
- **No cloud sync, no networking, no auto-update.**
- **No change to the explicit-save model.** Unsaved session data remains memory-only.

## Known Limitations

- Orphan cleanup permanently deletes files (not moved to Trash). A confirmation alert warns before deletion.
- Storage warning thresholds are advisory — no hard caps or automatic pruning.
- The storage dashboard does not show historical trends or graphs.
- Missing blob entries must be manually deleted from Saved History.
- Clear Saved History may leave orphan blobs if individual blob deletes fail — use Clean Up Orphan Blobs to address this.
- Image/PDF pasteback fidelity varies by target app (existing limitation, unchanged).

## Test Results

- **752 tests passing** (was 700 in Phase 14A, 52 new Phase 15 tests)
- Build succeeds
- Release verification passes
- Local QA install succeeds

## Files Changed

### New Files
- `Sources/.../BlobIntegrityAuditor.swift`
- `Tests/.../Phase15Tests.swift`

### Modified Files
- `StorageInspector.swift` — StorageBreakdownSnapshot, StorageWarningLevel, breakdown()
- `SavedHistoryStore.swift` — fetchCountByKind()
- `PreferencesViewModel.swift` — storage dashboard state, Phase 15 callbacks
- `PreferencesView.swift` — Storage section dashboard
- `SavedHistoryView.swift` — footer blob info
- `SavedHistoryWindowController.swift` — blob info passing
- `SettingsManager.swift` — blob warning thresholds
- `AppCoordinator.swift` — orphan cleanup, diagnostic report, storage actions
- `PreferencesWindowController.swift` — Phase 15 wiring
- `TESTING.md` — Phase 15 QA checklist
- `README.md` — Current Scope updated
- `ARCHITECTURE.md` — Implemented through Phase 15

## Next Phase

**Phase 15A — Storage QA:** Manual verification of storage workflows before proceeding to Phase 16 (Polish: HEIC/GIF/BMP support, richer preview UI).
