# Phase 14A PDF QA Results

## Metadata

| Field | Value |
|-------|-------|
| Tester | (manual — fill after QA run) |
| Date | (manual) |
| macOS version | (manual) |
| Mac model | (manual) |
| Apple Silicon / Intel | (manual) |
| App version | Alpha 0.3.0 |
| Build number | (manual — from git commit) |
| Git commit | (manual) |
| Signed / Ad-hoc | (manual) |
| Accessibility granted | (manual — yes/no) |
| Test summary | (manual — PASS/FAIL/BLOCKED) |

---

## PDF Capture Sources

| # | Source App | Copy Method | Detected as PDF? | Page Count Shown? | Thumbnail Shown? | Kind | Pass/Fail | Notes |
|---|-----------|------------|--------------------|---------------------|--------------------|------|-----------|-------|
| 1 | Preview (Copy page) | Cmd+C on page | | | | pdf | | com.adobe.pdf type |
| 2 | Preview (Select All, Copy) | Cmd+A, Cmd+C | | | | pdf | | Full PDF data |
| 3 | Safari (Copy PDF content) | If browser copies PDF | | | | pdf | | May vary by browser |
| 4 | Mail (Copy PDF attachment) | Copy from Mail | | | | pdf | | |
| 5 | Notes (Copy PDF content) | Copy from Notes | | | | pdf | | |
| 6 | Finder (Copy PDF file) | Cmd+C on PDF file | N/A | N/A | N/A | fileReference | | Must remain fileReference |
| 7 | Generated single-page PDF | Copy from Preview | | | | pdf | | |
| 8 | Generated multi-page PDF | Copy from Preview | | | | pdf | | |
| 9 | TextEdit (Copy text) | Cmd+C | N/A | N/A | N/A | plainText | | Must NOT be PDF |

---

## PDF Pasteback Targets

| # | Target App | Paste Mode | Paste Result | PDF Appears? | Text Fallback? | Pass/Fail | Notes |
|---|-----------|------------|-------------|-------------|----------------|-----------|-------|
| 1 | Preview | Copy Only | | | [PDF] text | | Opens as new document |
| 2 | Mail compose | Copy Only | | | [PDF] text | | Typically accepts as attachment |
| 3 | Finder | Copy Only | | | [PDF] text | | Pastes as .pdf clipping |
| 4 | Notes | Copy Only | | | [PDF] text | | Varies by Notes version |
| 5 | TextEdit (plain text) | Copy Only | | | [PDF] text only | | Expected text fallback |
| 6 | Safari | Copy Only | | | [PDF] text | | Browser-dependent |

---

## Pasteboard Diagnostics (PDF Fields)

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | `hasPDF` reports true for PDF pasteboard content | | |
| 2 | `pdfTypes` lists known PDF UTIs present | | |
| 3 | `pdfByteCountByType` reports byte counts per UTI | | |
| 4 | `chosenPDFType` shows first priority PDF type | | |
| 5 | `pdfWithinSessionCap` reports true for PDFs under 25 MB | | |
| 6 | `firstPDFTypeOrder` shows PDF types in pasteboard order | | |
| 7 | No PDF data dumped in diagnostics | N/A | UTIs/byte counts only |

---

## Saved PDF Behavior

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Save PDF from Quick Switcher (star click) | | |
| 2 | Saved PDF appears in Saved History with thumbnail | | |
| 3 | Page count shown in Saved History subtitle | | |
| 4 | Copy saved PDF back to pasteboard | | |
| 5 | Paste saved PDF to target app | | |
| 6 | Delete saved PDF removes it from Saved History | | |
| 7 | Delete saved PDF removes blob file | | Verify with StorageInspector |
| 8 | Missing blob entry shows error state (not crash) | | |
| 9 | Copy/Paste disabled for missing blob entries | | |

---

## Blob Cleanup

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Clear Saved History removes all PDF blobs | | |
| 2 | Clear All Data removes Blobs directory (PDF + image) | | |
| 3 | Delete individual saved PDF removes its blob | | |
| 4 | Delete individual saved PDF removes its thumbnail | | |
| 5 | Storage warning shown at 250 MB threshold | | |
| 6 | Blob storage size reflects PDF + image usage in Preferences | | |
| 7 | Storage display updates after PDF save/delete | | |

---

## PDF Thumbnail / Page Count

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Single-page PDF shows "1 page" | | |
| 2 | Multi-page PDF shows correct page count | | |
| 3 | Thumbnail generated for first page | | |
| 4 | Thumbnail preserves aspect ratio | | |
| 5 | Thumbnail capped at 256px max dimension | | |
| 6 | Invalid PDF returns nil thumbnail (no crash) | | |
| 7 | Invalid PDF returns nil page count (no crash) | | |
| 8 | Huge page dimensions do not crash | | |
| 9 | Thumbnail failure does not block capture | | |
| 10 | Page count failure does not block capture | | |

---

## PDF Detection Priority

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | File reference beats PDF (Finder PDF file copy) | N/A | Unit tested |
| 2 | URL beats PDF (when URL type present) | N/A | Unit tested |
| 3 | Image beats PDF (when image data present) | N/A | Unit tested |
| 4 | PDF beats rich text/RTF | N/A | Unit tested |
| 5 | PDF beats HTML | N/A | Unit tested |
| 6 | Unsupported blob type ignored | N/A | Unit tested |
| 7 | Invalid PDF data handled gracefully | N/A | Unit tested |
| 8 | oversized PDF (> 25 MB) skipped | | |

---

## PDF Size Limits

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Copy PDF under 25 MB → captured | | |
| 2 | Copy PDF over 25 MB → skipped (falls back to text if available) | | |
| 3 | Save PDF under 25 MB → saved | | |
| 4 | Save PDF over 25 MB → error message shown | | |

---

## Privacy Verification

| # | Check | Verified? | Notes |
|---|-------|-----------|-------|
| 1 | No OCR performed on PDFs | N/A | Code audit confirms |
| 2 | No PDF text extraction | N/A | Code audit confirms |
| 3 | No PDF content indexing | N/A | Code audit confirms |
| 4 | No embedded image extraction | N/A | Code audit confirms |
| 5 | No network access | N/A | Code audit confirms |
| 6 | No automatic disk persistence for unsaved PDFs | N/A | Code audit confirms |
| 7 | Saved PDFs persist only after explicit save | N/A | Code audit confirms |
| 8 | Clear Current Session releases session PDF memory | | |
| 9 | Clear Saved History deletes PDF blobs best-effort | | Unit tests pass |
| 10 | Clear All Data deletes Blobs directory best-effort | | Unit tests pass |
| 11 | No secure deletion claim | N/A | Code audit confirms |
| 12 | Finder PDF file copy is fileReference, not PDF blob | N/A | Unit tested |

---

## Quick Switcher UI (PDF)

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | PDF entry shows thumbnail if generated | | |
| 2 | Row not oversized for PDF entries | | |
| 3 | Title/subtitle readable | | |
| 4 | Page count and file size shown in subtitle | | |
| 5 | Star remains easy to click | | |
| 6 | Row click copies/pastes PDF | | |
| 7 | Context menu works for PDF entries | | |

---

## Saved History UI (PDF)

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | PDF thumbnail visible | | |
| 2 | Missing blob state clear (orange warning + "Missing file") | | |
| 3 | Copy/Paste disabled for missing blob entries | | |
| 4 | Delete still works for missing blob entries | | |

---

## Regression Checks

| # | Test | Result | Notes |
|---|------|--------|-------|
| 1 | Plain text capture unchanged | | |
| 2 | URL capture unchanged | | |
| 3 | File reference capture unchanged | | |
| 4 | Rich text / HTML capture unchanged | | |
| 5 | Image capture unchanged | | |
| 6 | Shortcut customization persists | | |
| 7 | Star click save still works | | |
| 8 | Copy Only still works | | |
| 9 | Automatic Paste still works / falls back | | |
| 10 | Clear All Data resets everything | | |
| 11 | 640+ tests pass | | |
| 12 | Build succeeds | | |
| 13 | Release verification passes | | |
| 14 | Local QA install succeeds | | |

---

## P0/P1 Bugs Found

| # | Severity | Description | Fixed? | Notes |
|---|----------|-------------|--------|-------|
| | | | | |

---

## P2 Deferred Issues

| # | Description | Notes |
|---|-------------|-------|
| 1 | PDF text extraction not supported | Intentionally out of scope — no OCR/content indexing |
| 2 | Same visual PDF with different bytes not deduping | P2 polish — hash is byte-based |
| 3 | Target-app-specific PDF paste fidelity | P2 polish — depends on receiving app |
| 4 | PDF thumbnail visual polish | P2 polish |
| 5 | Richer PDF preview/detail viewer | P2 polish — no page navigation or full viewer |
| 6 | PDF content indexing for search | P2 — intentionally out of scope |
| 7 | Embedded PDF image extraction | P2 — intentionally out of scope |
| 8 | Arbitrary blob capture | P2 — deferred past v1 |
| 9 | Unknown UTI capture | P2 — deferred past v1 |
| 10 | HEIC/GIF/BMP image formats | P2 — deferred |
| 11 | Finder pasteback of PDFs | P2 — target-app dependent |

---

## Test Summary

- **Phase 14A unit tests added:** (manual — count from Phase14ATests.swift)
- **Total test count:** (manual — from swift test)
- **PasteboardDiagnostics PDF fields:** Implemented (hasPDF, pdfTypes, pdfByteCountByType, chosenPDFType, pdfWithinSessionCap, firstPDFTypeOrder)
- **PDF detection tests:** Added
- **PDF thumbnail/page count tests:** Added
- **Blob edge case tests:** Added
- **Pasteback hardening tests:** Added
- **Regression tests:** Added

---

## Known Limitations (Phase 14A)

1. **PDF capture:** com.adobe.pdf and public.pdf types only. No arbitrary blob or unknown UTI capture.
2. **PDF pasteback:** Target-app dependent. Some apps may not accept PDF pasteback.
3. **Saved PDF blobs:** Local filesystem only. No cloud sync, no network.
4. **Finder PDF file copies:** Captured as file references, not PDF blobs.
5. **PDF size caps:** Session: 25 MB. Saved: 25 MB. Larger PDFs ignored or rejected.
6. **No OCR, no text extraction, no content indexing.**
7. **PDF thumbnail:** First page only, 256px max, PNG.
8. **PDF page count:** Requires PDFKit to parse successfully.
9. **Arbitrary blob capture:** Not yet implemented (deferred past v1).
10. **PDF text search:** Not supported — search matches only metadata (kind, UTI, "pdf" keyword).
