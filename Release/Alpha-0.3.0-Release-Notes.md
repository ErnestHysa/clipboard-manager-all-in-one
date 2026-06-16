# Alpha 0.3.0 Release Notes — Phase 14 PDF Capture

**Status:** IMPLEMENTED — ready for local QA
**Date:** June 17, 2026
**Phase:** 14 — PDF clipboard capture
**Version:** Alpha 0.3.0
**Build:** 24

---

## What's New

### PDF Capture

- PDF data on the clipboard is now captured when the app is running and capture is enabled.
- Supported PDF pasteboard types: `com.adobe.pdf`, `public.pdf`.
- PDF capture priority: file references > URL > image > PDF > rich text > HTML > plain text.
- Finder PDF file copies remain file references (not PDF content capture).

### PDF Session & Storage

- Current session PDF data is memory-only — clears on quit.
- Saved PDF persistence is explicit-save only (star icon or Cmd+S).
- Saved PDF blobs are stored as files in `~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/`.
- SwiftData stores PDF metadata only (page count, byte count, hash, etc.) — never the PDF data itself.

### PDF Preview & Pasteback

- First-page thumbnail generated for PDF entries (256px max, PNG) using PDFKit.
- Page count metadata displayed in Quick Switcher and Saved History.
- PDF pasteback writes `com.adobe.pdf` with `[PDF]` plain text fallback.
- Automatic Paste support (best-effort, target-app dependent).

### Size Caps

- Session PDF cap: 25 MB.
- Saved PDF cap: 25 MB.
- Oversized PDFs are skipped with fallback to plain text if available.

---

## What's NOT Included

- No arbitrary blob or unknown UTI capture.
- No GIF, HEIC, BMP image format support.
- No PDF text extraction or content indexing.
- No OCR.
- No PDF viewer or page navigation.
- No embedded resource inspection.
- No network access.

---

## Privacy

- No OCR or text extraction from PDFs.
- No PDF content indexing.
- Session PDFs are memory-only.
- Saved PDFs are stored only after explicit save.
- Blob files are local-only — no upload, no cloud sync.
- Clear All Data deletes blob files (best-effort, no secure deletion guarantee).

---

## Known Limitations

- Different PDF encodings of the same content may not deduplicate.
- PDF content hash is byte-based (SHA-256 of raw PDF bytes).
- Thumbnail generation may fail for corrupt or malformed PDFs (graceful fallback to PDF icon).
- Pasteback fidelity depends on target app support.
- Page count requires PDFKit to parse the PDF successfully.

---

## Test Results

- 640 tests passing (0 failures).
- 52 new Phase 14 tests covering: PDF detection, capture priority, PDF hashing, thumbnail/page count, BlobStorageManager, saved history persistence, pasteback, and regression.
- Build succeeds.
- Release verification passes.
- Local QA install succeeds.

---

## Supported Capture Types (Full)

| Kind | Priority | Storage |
|---|---|---|
| File Reference | 1 | Paths in memory + saved history |
| URL | 2 | URL string + text fallback |
| Image | 3 | Memory (session) / Blob file (saved) |
| PDF | 4 | Memory (session) / Blob file (saved) |
| Rich Text (RTF) | 5 | Data + text fallback |
| HTML | 6 | Data + text fallback |
| Plain Text URL | 7 | Text in memory + saved history |
| Plain Text | 8 | Text in memory + saved history |

---

## Next Phase

- **Phase 14A: PDF QA hardening** — manual PDF capture QA, diagnostics extension, edge case handling.
- **Phase 15: Polish** — HEIC/GIF/BMP support, storage warnings, richer preview UI.
