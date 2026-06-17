# Alpha 0.4.0 — Storage QA Release Notes

## Phase 15A: Storage Management QA Hardening

### Release Metadata

| Field | Value |
|-------|-------|
| **Phase** | 15A |
| **App version** | Alpha 0.4.0 |
| **Date** | June 2026 |
| **Tests** | 802 (50 new in Phase 15A) |
| **New capture types** | None |

---

## What Was Tested

### Path Safety
- Symlink traversal protection added to all three Blobs/ enumeration loops (BlobIntegrityAuditor.audit(), StorageInspector.directorySize(), BlobStorageManager.totalBlobBytes())
- Symbolic-link directories are now skipped during enumeration
- Files resolving outside the base directory are filtered out
- `isUnsafePath()` checks block `../`, absolute paths, empty paths, and paths containing `/`
- Orphan cleanup checks `resolvingSymlinksInPath()` before any deletion
- Comprehensive path safety tests pass

### Blob Integrity
- Missing blob detection works correctly in audit
- Orphan blob detection works correctly in audit
- Invalid relative paths are detected and excluded from referenced sets
- Cleanup deletes only orphan files, never referenced blobs
- Cleanup handles missing Blobs/ directory gracefully
- Cleanup reports failures for files that cannot be deleted
- Cleanup rejects unsafe paths

### Storage Dashboard
- Counts by kind (text-like, image, PDF) verified
- Blob byte sizes summed correctly
- Missing and orphan counts reported
- Warning/critical thresholds verified with real files

### Storage Warnings
- Default thresholds: 250 MB (warning), 1 GB (critical)
- Warnings are advisory only — no automatic deletion occurs
- Thresholds reset with Clear All Data
- Preferences shows readable warning messages

### Clear Saved History
- Saved records and blob files removed (best-effort)
- Session unaffected
- Onboarding and settings NOT reset
- Orphan/missing counts update after clear

### Clear All Data
- Saved records cleared
- Blobs directory deleted (best-effort)
- Session cleared
- Saved markers reset
- Onboarding reset
- Exclusions cleared
- Paste mode reset to Copy Only
- Shortcut reset to default
- Storage dashboard reset
- Storage thresholds reset

### Diagnostic Report Privacy
- Report includes: date, version/build, storage paths, item counts, kind breakdown, metadata/blob sizes, missing/orphan counts, warning level, privacy notes
- Report does NOT include: raw clipboard text, raw URL contents, image/PDF data, base64, OCR mentions
- "No secure deletion is guaranteed" disclaimer is present (correctly stating limitation)

### Regression
- All 7 capture types (plain text, URL, file reference, rich text, HTML, image, PDF) save/delete verified
- Shortcut customization persists
- Star click save still works
- Copy Only still works
- Automatic Paste still falls back

---

## P0/P1 Bugs Found and Fixed

None. Phase 15 code was well-structured. Path safety hardening was preventative.

---

## P2 Issues Deferred

- Visual polish on storage dashboard
- Richer storage charts and trends
- Scheduled/automatic orphan cleanup
- Per-kind deletion filters
- Exact byte display mismatch
- Finder pasteback limitations (documented)
- Thumbnail visual polish

---

## Known Limitations

- No secure deletion guarantee
- No automatic deletion without user confirmation
- Storage warnings are advisory only
- Diagnostic report does not include raw clipboard/blob contents
- No OCR or image analysis
- No cloud sync
- No auto-update
- Path containment check in deletion uses string prefix comparison (theoretical sibling-directory edge case)
- Diagnostic report helper is duplicated in tests (keeps tests independent of production code changes)

---

## Storage Management Readiness

Storage management is ready for alpha testers. The storage dashboard, orphan cleanup, missing blob handling, and diagnostic report are all implemented, tested, and QA-hardened. Path safety protections are in place. All destructive operations require user confirmation.

---

## Next Phase

**Phase 16: Polish** — visual polish, release preparation, final QA before external alpha release.
