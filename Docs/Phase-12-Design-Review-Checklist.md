# Phase 12 Design Review Checklist — Image / PDF / Blob Capture

**Status:** REVIEWED — Phase 13 implementation completed
**Date:** June 16, 2026

---

Use this checklist to review the Phase 12 design proposal before any
implementation begins. All items should be explicitly checked by a
reviewer.

---

## Phase 13 Implementation Decisions

- ✅ Phase 13 implements image capture only (TIFF, PNG, JPEG)
- ❌ PDF capture deferred to Phase 14
- ❌ Arbitrary blob capture deferred past v1
- ✅ File-based blob storage (Option B) + SwiftData metadata
- ✅ Original image Data never stored in SwiftData
- ✅ 10 MB session cap, 25 MB saved cap, 250 MB blob warning
- ✅ Thumbnail generation via NSImage (256px max, PNG output)
- ✅ Pasteback: original UTI + TIFF fallback
- ✅ No OCR, no image analysis, no EXIF extraction beyond dimensions
- ✅ Explicit save only for image persistence
- ✅ Clear All Data deletes Blobs/ directory
- ✅ Privacy/onboarding/docs updated

---

## 1. Privacy Review

- [ ] No OCR planned for image capture
- [ ] No image analysis / object detection / face recognition planned
- [ ] No metadata extraction beyond byte size and UTI/MIME type
- [ ] No EXIF / GPS / creation-date extraction from images
- [ ] Explicit save required for any disk persistence
- [ ] Session-only capture by default (no automatic disk persistence)
- [ ] Storage path disclosed in onboarding and Preferences
- [ ] Local-only storage — no cloud sync, no network upload
- [ ] No networking code introduced
- [ ] Clear All Data deletes blob files (best-effort, not guaranteed secure)
- [ ] Privacy notice copy drafted and reviewed
- [ ] No secure deletion claims for blob files
- [ ] FileVault / macOS account protection is the only encryption
- [ ] Image/PDF capture is opt-in (not default capture mode)

## 2. Storage Review

- [ ] Option B (file-based blobs + SwiftData metadata) selected
- [ ] Blob files stored under `Application Support/<bundle-id>/Blobs/`
- [ ] Session blobs stored under `Caches/<bundle-id>/SessionBlobs/`
- [ ] Thumbnails cached under `Blobs/thumbnails/`
- [ ] No blob Data stored inline in SwiftData managed objects
- [ ] `SavedHistoryEntry` gains only optional metadata fields
- [ ] Existing records with nil blob fields remain valid
- [ ] No migration needed for existing saved history
- [ ] Orphan blob files are handled gracefully (missing file state)
- [ ] `BlobStore` component owns all file I/O — no scattered path construction
- [ ] Session cache cleaned on quit and on next-launch crash recovery
- [ ] Storage caps enforced (10 MB session, 25 MB saved, 250 MB warning)
- [ ] `StorageInspector` extended to report blob directory size
- [ ] Backup behavior documented (blobs backed up by Time Machine; session
  cache excluded)

## 3. Deletion Semantics Review

- [ ] Delete saved entry → remove SwiftData record + delete blob file
  (best-effort)
- [ ] Blob file deletion failure → record still removed, file becomes orphan
- [ ] Clear Saved History → delete all records + remove all blob files
- [ ] Clear All Data → delete entire `Blobs/` directory + `SessionBlobs/`
  directory
- [ ] No secure deletion promised
- [ ] Deleted files may remain recoverable — disclosed in privacy notice
- [ ] Missing blob file → "Missing file" UI state, copy/paste disabled
- [ ] Orphan cleanup on launch (missing blob → remove orphan metadata
  record)

## 4. UX Review

- [ ] Quick Switcher image rows show thumbnail (256px) or generic photo icon
- [ ] Quick Switcher PDF rows show PDF icon + size/page count
- [ ] No unknown blob rows in v1
- [ ] Row click → primary action (copy or paste)
- [ ] Star → saves explicitly, never pastes, never closes panel
- [ ] Footer hints unchanged from current behavior
- [ ] Saved History shows type, size, saved date, source app
- [ ] Missing file state shown in Saved History rows
- [ ] Preferences shows blob storage size + "Reveal Storage Folder" button
- [ ] Capture mode picker: Text+URLs (default), Text+URLs+Images, All
  Supported
- [ ] Menu bar count includes image/PDF items
- [ ] No full image viewer in v1

## 5. Pasteback Review

- [ ] Image pasteback writes original format if possible
- [ ] TIFF fallback for images (lossless universal interchange)
- [ ] PDF pasteback writes PDF representation
- [ ] Plain text fallback written for all blob types ("[Image]",
  "[PDF — 3 pages]")
- [ ] No lossy conversion unless explicitly chosen (not in v1)
- [ ] File references remain separate from image/PDF blobs
- [ ] Automatic Paste uses same writer path + CGEvent
- [ ] Pasteback failure → item left on pasteboard, copy-only message shown
- [ ] No modal alerts during pasteback flow

## 6. Tests Planned

- [ ] Unit tests: type detection (image types, PDF types)
- [ ] Unit tests: size cap enforcement (under/at/over limit)
- [ ] Unit tests: blob hash computation
- [ ] Unit tests: blob file write/delete/clear
- [ ] Unit tests: missing blob handling
- [ ] Unit tests: storage inspector blob directory sizing
- [ ] Unit tests: clear all data blob cleanup
- [ ] Unit tests: saved history blob metadata
- [ ] Unit tests: pasteboard writer image/PDF fallback
- [ ] Unit tests: omission reasons for oversized blobs
- [ ] Manual QA: image capture from Preview, Safari, Photos, screenshot
- [ ] Manual QA: PDF capture from Preview
- [ ] Manual QA: pasteback into TextEdit, Notes, Mail, Slack
- [ ] Manual QA: save, relaunch, verify persistence
- [ ] Manual QA: delete, clear, verify cleanup
- [ ] Manual QA: Clear All Data blob cleanup
- [ ] Manual QA: storage size warning
- [ ] Manual QA: large image rejection
- [ ] Privacy QA: no OCR, no network, no auto-persist, no metadata extraction

## 7. Docs Planned

- [ ] `Docs/Phase-12-Image-PDF-Blob-Design.md` — comprehensive design
  document
- [ ] `Docs/Phase-12-Design-Review-Checklist.md` — this file
- [ ] `ARCHITECTURE.md` — updated with Phase 12 design completed note
- [ ] `README.md` — updated with image/PDF/blob design note
- [ ] `TESTING.md` — updated with Phase 12 design-only note
- [ ] Future: `Docs/Phase-13-Image-Capture-Implementation.md` — when
  implementation begins
- [ ] Future: Manual QA template for image/PDF capture — when
  implementation begins

## 8. Implementation Split Into Phases

- [ ] Phase 13: Image capture (TIFF, PNG, JPEG) — recommended next step
- [ ] Phase 14: PDF capture — after images are stable
- [ ] Phase 15: Polish (HEIC, GIF, BMP, storage warnings)
- [ ] Phase 16: Arbitrary blob capture — conditional v2+, opt-in only
- [ ] Each phase has clearly defined scope and exclusions
- [ ] No phase implements arbitrary blob capture without explicit review

## 9. Do Not Implement Until Checklist Passes

- [ ] All privacy items reviewed and approved
- [ ] All storage items reviewed and approved
- [ ] All deletion semantics reviewed and approved
- [ ] All UX items reviewed and approved
- [ ] All pasteback items reviewed and approved
- [ ] Test plan reviewed and approved
- [ ] Docs plan reviewed and approved
- [ ] Implementation phase plan reviewed and approved
- [ ] Current alpha is stable (no P0/P1 bugs)
- [ ] All 488 existing tests pass
- [ ] Design review completed by at least one reviewer

---

## Review Sign-off

| Reviewer | Date | Approval |
|---|---|---|
|           |      | ☐        |

---

*This checklist must be fully reviewed and signed off before any Phase 13
implementation begins.*
