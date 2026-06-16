# Alpha 0.2.0 — Image QA Harden Release Notes

**Version:** Alpha 0.2.0
**Phase:** 13A (Image Capture QA Hardening)
**Date:** June 17, 2026

## What Was Tested

Manual QA and automated testing for image clipboard capture (TIFF, PNG, JPEG) across:

- **Image sources:** Screenshots, Preview, Safari, Notes, Mail, Photos, Slack, Discord, Notion
- **Target apps:** TextEdit, Notes, Mail, Preview, Slack, Discord, plain text editors, Finder
- **Capture modes:** Copy Only, Automatic Paste
- **Storage:** Session (memory-only), Saved History (blob files + SwiftData metadata), blob cleanup
- **Pasteback:** Original image type + TIFF fallback + `[Image]` text fallback
- **Privacy:** No OCR, no image analysis, no network, no EXIF beyond dimensions

## Supported Image Types

| Type | UTI | Capture | Session | Save | Thumbnail |
|------|-----|---------|---------|------|-----------|
| TIFF | public.tiff | ✓ | Memory | Blob file | ✓ |
| PNG | public.png | ✓ | Memory | Blob file | ✓ |
| JPEG | public.jpeg / public.jpg | ✓ | Memory | Blob file | ✓ |

## Image Capture Priority

```
fileReference > URL > image > richText/RTF > HTML > plainText URL > plainText
```

Finder image file copies remain file references, not image blob captures.

## Size Caps

| Cap | Value |
|-----|-------|
| Session image max | 10 MB |
| Saved image max | 25 MB |
| Saved blob warning threshold | 250 MB |
| Thumbnail max dimension | 256 px |

## Known Limitations

- **Image formats:** TIFF, PNG, JPEG only. No PDF, GIF, HEIC, BMP, or arbitrary blobs.
- **Image pasteback:** Target-app dependent. Some apps may not accept image pasteback. Text fallback `[Image]` is always provided.
- **File references:** Finder image file copies are captured as file references, not image blobs.
- **No OCR, no image analysis, no EXIF beyond dimensions.**
- **Saved image blobs:** Local filesystem only. No cloud sync, no network.
- **Same visual image with different encoding:** Not deduplicated (P2).
- **Thumbnail visual polish:** Deferred (P2).
- **Target-app-specific paste fidelity variations:** Deferred (P2).

## QA Status

- Phase 13A unit tests added for diagnostics, blob edge cases, pasteback hardening, and regression
- PasteboardDiagnostics extended with image fields (hasImage, imageTypes, imageByteCountByType, chosenImageType, imageWithinSessionCap)
- Blob storage edge cases tested (missing blob, corrupted path, delete with absent directory, clear all)
- Pasteback hardening (original type, TIFF fallback, text fallback, invalid data, missing blob)
- Manual QA template created at `QA/Results-Phase-13A-Image-QA.md`

## Ready for Alpha Testers?

Yes. Image capture is hardened and tested. Alpha testers should run the manual QA matrix in `QA/Results-Phase-13A-Image-QA.md` using:

```bash
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```
