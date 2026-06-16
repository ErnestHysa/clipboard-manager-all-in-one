# Alpha 0.2.0 Release Notes

**Version:** 0.2.0
**Build:** Phase 13
**Date:** June 16, 2026

---

## What's New in Alpha 0.2.0

### Image Capture

This release adds image clipboard capture for common image formats.

**Supported image types:**
- TIFF (`public.tiff`)
- PNG (`public.png`)
- JPEG (`public.jpeg`)

**Capture behavior:**
- Images copied as image data (e.g., from Preview's Edit > Copy, screenshots to clipboard, browser Copy Image) are captured as image entries.
- Finder image file copies remain file references — not image blob capture.
- Image session entries are memory-only and cleared on quit.
- Images are only persisted to disk when explicitly saved.
- Thumbnails (256px max) are generated for Quick Switcher and Saved History preview.

**Image pasteback:**
- Original image format is written to the pasteboard on copy/paste.
- TIFF fallback ensures maximum target app compatibility.
- "[Image]" plain text fallback for targets that don't accept images.

**Size caps:**
- 10 MB max per session image.
- 25 MB max per saved image.
- 250 MB total saved blob storage warning.

**Privacy:**
- No OCR or image analysis is performed.
- No EXIF metadata extraction beyond basic dimensions.
- Saved images use file-based blob storage outside SwiftData.
- Blob files stored at `~/Library/Application Support/com.local.clipboard-manager-all-in-one/Blobs/`.
- Clear All Data deletes blob files (best-effort, no secure deletion guarantee).

### What's NOT Included

- **No PDF capture.** PDFs are still skipped.
- **No GIF, HEIC, or BMP support.** Only TIFF, PNG, and JPEG.
- **No arbitrary blob or unknown UTI capture.**
- **No OCR or image analysis.**
- **No full image viewer.** Images show as thumbnails only.
- **No image editing.**

### Breaking Changes

None. All existing saved history entries remain compatible. New blob metadata fields are optional and default to nil for existing records.

### Known Limitations

- Different encodings of the same visual image (e.g., PNG vs JPEG) may not deduplicate.
- Image pasteback fidelity depends on the target app — some apps may not accept certain image formats.
- Saved images with missing blob files show "Missing image file" state in Saved History.
- Orphan blob files are possible if file deletion fails (accepted as best-effort for v1).
- No secure deletion guarantee for blob files.

---

## Previous Release (Alpha 0.1.0)

Initial alpha with plain text, URL, file reference, rich text, and HTML capture. See `Release/Alpha-0.1.0-Release-Notes.md` for details.
