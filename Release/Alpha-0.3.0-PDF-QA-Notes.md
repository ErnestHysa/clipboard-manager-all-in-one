# Alpha 0.3.0 PDF QA Release Notes — Phase 14A

**Status:** IMPLEMENTED — ready for manual QA
**Date:** June 17, 2026
**Phase:** 14A — PDF capture QA hardening
**Version:** Alpha 0.3.0
**Build:** 25

---

## What Was Tested

### PDF Diagnostics Enhancement
- `PasteboardDiagnosticSnapshot` extended with PDF-specific fields:
  - `pdfTypes` — array of PDF UTIs on pasteboard
  - `pdfByteCountByType` — byte counts per PDF UTI
  - `chosenPDFType` — first-priority PDF type (com.adobe.pdf > public.pdf)
  - `pdfWithinSessionCap` — whether PDF is under 25 MB session cap
  - `firstPDFTypeOrder` — PDF types in pasteboard priority order
- No PDF data dumped in diagnostics (UTIs and byte counts only).

### PDF Detection Priority (Verified)
- File reference > URL > image > PDF > rich text > HTML > plain text URL > plain text
- Empty PDF data falls through to text fallback
- Nil PDF data falls through to next priority
- Unsupported blob types ignored (no unknown UTI capture)

### PDF Thumbnail / Page Count (Hardened)
- Invalid PDF data returns nil (no crash)
- Empty data returns nil (no crash)
- Multi-page page count verified
- Thumbnail preserves aspect ratio
- Default max dimension 256px enforced
- First-page-only thumbnail generation

### PDF Blob Storage (Hardened)
- Missing PDF blob read returns nil (no crash)
- Missing PDF blob/thumbnail delete does not crash
- Corrupted relative paths rejected
- `deleteAllBlobs()` safe when directory absent
- `totalBlobBytes()` includes PDF blobs
- Total blob bytes includes image + PDF combined
- PDF blob relative paths are simple filenames (no traversal)

### PDF Saved History (Hardened)
- Delete saved PDF removes blob file and thumbnail
- Clear all saved removes both image and PDF blobs
- Storage inspector reflects PDF blob directory size
- Storage inspector total includes image + PDF combined

### PDF Pasteback (Hardened)
- PDF pasteboard write includes `com.adobe.pdf` type
- Text fallback `[PDF]` always present on pasteboard
- Page count included in text fallback (`[PDF — 3 pages]`)
- Invalid PDF data handled gracefully (no crash)
- Missing blob falls back to `[PDF]` text

### Privacy Verification
- No extracted PDF text in searchable content
- PDF preview title is always `[PDF]`, not file content
- PDF entry plain text is fallback only, no extracted content
- Finder PDF file copies remain file references
- No OCR, no text extraction, no content indexing
- No network access
- No automatic disk persistence for unsaved PDFs

### Regression
- All 7 capture types verified (plain text, URL, file reference, rich text, HTML, image, PDF)
- Shortcut customization preserved
- Copy Only still default
- Session still memory-only

---

## Supported PDF Types

| Type | Priority | Notes |
|------|----------|-------|
| `com.adobe.pdf` | 1 (first) | Most common PDF pasteboard type |
| `public.pdf` | 2 | UTI-standard PDF type |

---

## Known PDF Limitations

1. **PDF capture:** com.adobe.pdf and public.pdf only. No arbitrary blob or unknown UTI capture.
2. **PDF pasteback:** Target-app dependent. Some apps may not accept PDF pasteback.
3. **Saved PDF blobs:** Local filesystem only. No cloud sync, no network.
4. **Finder PDF file copies:** Captured as file references, not PDF blobs.
5. **PDF size caps:** Session: 25 MB. Saved: 25 MB.
6. **No PDF text extraction, no OCR, no content indexing.**
7. **PDF thumbnail:** First page only, 256px max, PNG.
8. **PDF page count:** Requires PDFKit to parse successfully.
9. **Arbitrary blob capture:** Not yet implemented (deferred past v1).
10. **Different PDF encodings** of the same content may not deduplicate.

---

## Test Results

- **700 tests passing (0 failures)**
- 60 new Phase 14A tests covering: diagnostics, detection priority, thumbnail/page count, blob edge cases, saved history cleanup, storage inspector, pasteback hardening, payload edge cases, privacy verification, and regression.
- Build succeeds.
- Release verification passes.
- Local QA install succeeds.

---

## PDF Capture Readiness

PDF capture is ready for alpha tester use with the following caveats:

- **Pasteback is target-app dependent**: Mail and Preview typically accept PDF pasteback; plain text editors receive `[PDF]` text only.
- **Thumbnails are first-page only**: Multi-page PDFs show only the first page in Quick Switcher and Saved History.
- **No PDF search beyond metadata**: Searching for "pdf" matches PDF entries, but text within PDFs is not indexed.
- **Finder PDF copies are file references**: Copying a PDF file in Finder stores the file path, not the PDF content.

---

## Next Phase

- **Phase 15: Polish** — HEIC/GIF/BMP support, storage warnings refinement, richer preview UI, or continue with more PDF/image QA if manual testing surfaces P0/P1 bugs.
