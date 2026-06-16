# Phase 13A Image QA Results

## Metadata

| Field | Value |
|-------|-------|
| Tester | (manual — fill after QA run) |
| Date | (manual) |
| macOS version | (manual) |
| Mac model | (manual) |
| Apple Silicon / Intel | (manual) |
| App version | Alpha 0.2.0 |
| Build number | (manual — from git commit) |
| Git commit | (manual) |
| Signed / Ad-hoc | (manual) |
| Accessibility granted | (manual — yes/no) |
| Test summary | (manual — PASS/FAIL/BLOCKED) |

---

## Image Capture Sources

| # | Source App | Image Type | Detected as Image? | Thumbnail Shown? | Kind | Pass/Fail | Notes |
|---|-----------|------------|--------------------|--------------------|------------------|-----------|-------|
| 1 | Screenshot (Cmd+Shift+Ctrl+4) | PNG | | | image | | |
| 2 | Preview (Copy) | PNG/TIFF | | | image | | |
| 3 | Safari (Copy Image) | PNG/JPEG | | | image | | |
| 4 | Notes (Copy Image) | PNG | | | image | | |
| 5 | Mail (Copy Image) | PNG/JPEG | | | image | | |
| 6 | Photos (Copy Image) | JPEG | | | image | | |
| 7 | Slack (Copy Image) | PNG | | | image | | |
| 8 | Discord (Copy Image) | PNG | | | image | | |
| 9 | Notion (Copy Image) | PNG | | | image | | |
| 10 | Finder (Copy Image File) | N/A | N/A | N/A | fileReference | | Must remain fileReference |

---

## Image Pasteback Targets

| # | Target App | Paste Mode | Paste Result | Image Appears? | Text Fallback? | Pass/Fail | Notes |
|---|-----------|------------|-------------|----------------|----------------|-----------|-------|
| 1 | TextEdit (rich text) | Copy Only | | | | | |
| 2 | Notes | Copy Only | | | | | |
| 3 | Mail compose | Copy Only | | | | | |
| 4 | Preview | Copy Only | | | | | |
| 5 | Slack | Copy Only | | | | | |
| 6 | Discord | Copy Only | | | | | |
| 7 | Plain text editor | Copy Only | | | | Only [Image] text |
| 8 | Finder | Copy Only | | | | Only [Image] text |

---

## Saved Image Behavior

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Save image from Quick Switcher (star click) | | |
| 2 | Saved image appears in Saved History with thumbnail | | |
| 3 | Copy saved image back to pasteboard | | |
| 4 | Paste saved image to target app | | |
| 5 | Delete saved image removes it from Saved History | | |
| 6 | Delete saved image removes blob file | | Verify with StorageInspector |
| 7 | Missing blob entry shows error state (not crash) | | |

---

## Blob Cleanup

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Clear Saved History removes all blobs | | |
| 2 | Clear All Data removes Blobs directory | | |
| 3 | Delete individual saved image removes its blob | | |
| 4 | Storage warning shown at 250 MB threshold | | |
| 5 | Blob storage size reflected in Preferences | | |

---

## Privacy Verification

| # | Check | Verified? | Notes |
|---|-------|-----------|-------|
| 1 | No OCR performed on images | N/A | Code audit confirms |
| 2 | No image analysis performed | N/A | Code audit confirms |
| 3 | No network access | N/A | Code audit confirms |
| 4 | No EXIF extraction beyond dimensions | N/A | Code audit confirms |
| 5 | No automatic disk persistence for unsaved images | N/A | Code audit confirms |
| 6 | Saved images persist only after explicit save | N/A | Code audit confirms |
| 7 | Clear Current Session releases session image memory | | |
| 8 | Clear Saved History deletes image blobs best-effort | | Unit tests pass |
| 9 | Clear All Data deletes Blobs directory best-effort | | Unit tests pass |
| 10 | No secure deletion claim | N/A | Code audit confirms |

---

## P0/P1 Bugs Found

| # | Severity | Description | Fixed? | Notes |
|---|----------|-------------|--------|-------|
| | | | | |

---

## P2 Deferred Issues

| # | Description | Notes |
|---|-------------|-------|
| 1 | HEIC/GIF/BMP not supported | Intentionally out of scope |
| 2 | PDF capture not supported | Phase 14+ |
| 3 | Arbitrary blob capture not supported | Phase 14+ |
| 4 | Same visual image with different encoding not deduping | P2 polish |
| 5 | Richer image preview/detail viewer | P2 polish |
| 6 | Target-app-specific paste fidelity variations | P2 polish |
| 7 | Thumbnail visual polish | P2 polish |
| 8 | Finder pasteback of images is text-only | Expected behavior |

---

## Test Summary

- **Phase 13A unit tests added:** (manual — count from Phase13ATests.swift)
- **Total test count:** (manual — from swift test)
- **PasteboardDiagnostics image fields:** Implemented (hasImage, imageTypes, imageByteCountByType, chosenImageType, imageWithinSessionCap, firstItemImageTypeOrder)
- **Blob edge case tests:** Added
- **Pasteback hardening tests:** Added
- **Regression tests:** Added

---

## Known Limitations (Phase 13A)

1. **Image capture:** TIFF, PNG, JPEG only. No HEIC, GIF, BMP, or other formats.
2. **Image pasteback:** Target-app dependent. Some apps may not accept image pasteback.
3. **Saved image blobs:** Local filesystem only. No cloud sync, no network.
4. **Finder image file copies:** Captured as file references, not image blobs.
5. **Image size caps:** Session: 10 MB. Saved: 25 MB. Larger images ignored or rejected.
6. **No OCR, no image analysis, no EXIF beyond dimensions.**
7. **PDF capture:** Not yet implemented (Phase 14+).
8. **Arbitrary blob capture:** Not yet implemented (Phase 14+).
