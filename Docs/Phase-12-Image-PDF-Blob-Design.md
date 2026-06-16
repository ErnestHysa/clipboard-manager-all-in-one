# Phase 12 Design Proposal — Image, PDF, and Blob Capture

**Status:** Design-only — no runtime implementation
**Date:** June 16, 2026
**Phase:** 12 — Design completed, implementation deferred
**App:** Clipboard Manager All In One (Alpha 0.1.0, build 19)

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Current Supported Formats](#2-current-supported-formats)
3. [Proposed Future Formats](#3-proposed-future-formats)
4. [Pasteboard Type Matrix](#4-pasteboard-type-matrix)
5. [Storage Model Options](#5-storage-model-options)
6. [Privacy Model](#6-privacy-model)
7. [UX Model](#7-ux-model)
8. [Saved History Model](#8-saved-history-model)
9. [Preview / Thumbnail Strategy](#9-preview--thumbnail-strategy)
10. [Pasteback Strategy](#10-pasteback-strategy)
11. [Hashing / Dedup Strategy](#11-hashing--dedup-strategy)
12. [Limits and Guardrails](#12-limits-and-guardrails)
13. [Migration Strategy](#13-migration-strategy)
14. [Testing Strategy](#14-testing-strategy)
15. [Risks and Mitigations](#15-risks-and-mitigations)
16. [Recommended Implementation Phases](#16-recommended-implementation-phases)
17. [Final Recommendation](#17-final-recommendation)

---

## 1. Executive Summary

This document presents a design proposal for adding image, PDF, and arbitrary
blob capture to the existing Clipboard Manager All In One macOS app.

**Current state (Phase 11A):** The app captures plain text, URLs, file
references, rich text (RTF), and HTML. Images, PDFs, and arbitrary blobs are
explicit NOT captured. The `ClipboardKind` enum already defines `.image`,
`.pdf`, `.color`, `.mixed`, and `.unsupported` cases. The
`RepresentationStorage` enum already defines `.blob(filename:scope:)`. The
`BlobScope` enum already defines `.sessionCache` and `.saved`. These type
definitions are scaffolding only — no runtime code uses them for
non-text capture.

**Goal of this design:** Produce a detailed, implementable plan for whether
and how image/PDF/blob capture should be added. This is a design artifact
only. No runtime behavior changes are being made.

**Recommendation:** Defer image/PDF/blob capture to a future phase
(Phase 13+). When implemented, start with images only, use file-based blob
storage under Application Support (never inside SwiftData), enforce strict
size caps, require explicit save for any persistence, and never capture
arbitrary unknown blobs automatically. PDF support should follow images, and
arbitrary blob capture should remain opt-in or never-auto in v1.

---

## 2. Current Supported Formats

| Kind | UTI / PasteboardType | Storage Method | Status |
|---|---|---|---|
| Plain text | `public.utf8-plain-text`, `.string` | In-memory string + SwiftData saved text | **Implemented** |
| URL | `.URL`, plain text http(s) detection | In-memory URL string + SwiftData saved URL | **Implemented** |
| File reference | `.fileURL`, `public.file-url` | In-memory path strings only (no file contents) | **Implemented** |
| Rich text (RTF) | `.rtf`, `public.rtf` | In-memory Data + SwiftData saved Data, 1 MB cap | **Implemented** |
| HTML | `.html`, `public.html` | In-memory Data + SwiftData saved Data, 1 MB cap | **Implemented** |

**Not implemented:**
- Images (TIFF, PNG, JPEG, GIF, HEIC, BMP)
- PDFs
- Arbitrary / unknown pasteboard types
- Colors
- File contents (only path references)
- Promised files

---

## 3. Proposed Future Formats

### 3.1 Image Capture

Support reading common image types from the pasteboard:

- `NSPasteboard.PasteboardType.tiff` (`public.tiff`)
- `NSPasteboard.PasteboardType.png` (`public.png`)
- `public.jpeg`
- `com.compuserve.gif` (GIF)
- `public.heic` / `public.heif` (HEIC)
- `com.microsoft.bmp` (BMP)

Capture behavior:

- Read image data as `Data` from the pasteboard.
- Store as a blob file (not in-memory Data) if exceeding a small threshold
  (e.g., 100 KB).
- For very small images (under 100 KB), consider in-memory `Data` storage.
- Session-only by default; no automatic disk persistence.
- Explicit save copies blob to saved blob directory.

### 3.2 PDF Capture

Support reading PDF data from the pasteboard:

- `NSPasteboard.PasteboardType.pdf` (`com.adobe.pdf`)
- `public.pdf` if available

Capture behavior:

- Read PDF data as `Data` from the pasteboard.
- Always store as a blob file (PDFs can be multi-megabyte).
- Session-only by default; no automatic disk persistence.
- Explicit save copies blob to saved blob directory.

### 3.3 Arbitrary Blob Capture (Deferred / Opt-in Only)

Arbitrary or unknown pasteboard types should NOT be captured automatically
in any phase. If ever supported, it would be:

- Opt-in via an advanced "Capture All Supported Types" mode.
- Subject to strict size caps (default 5 MB per item).
- Metadata-only (type identifier, byte count) unless the user explicitly
  enables raw capture.
- Never persisted to saved history automatically.

### 3.4 What Is Explicitly Excluded

- **No OCR of images.** No text extraction from screenshots or photos.
- **No image analysis.** No object detection, no face detection, no content
  classification.
- **No metadata extraction** beyond basic byte size and UTI/MIME type.
- **No network access** for thumbnail generation or format conversion.
- **No video**, audio, or other media types.
- **No color picker data** (`.color` type) in initial phases.
- **No promised files** (`NSPasteboard.PasteboardType.promisedFileURL`).

---

## 4. Pasteboard Type Matrix

### Images

| UTI / Type | Should Capture? | Phase | Memory Impact | Disk Impact | Preview Strategy | Pasteback Fidelity | Privacy Risk | Recommendation |
|---|---|---|---|---|---|---|---|---|
| `public.tiff` | Yes (images phase) | Phase 13 | Low (ref only) | Medium (blob file) | Thumbnail (256px JPEG) | High (TIFF write-back) | Low (no OCR) | Capture |
| `public.png` | Yes (images phase) | Phase 13 | Low (ref only) | Medium (blob file) | Thumbnail (256px PNG) | High (PNG write-back) | Low (no OCR) | Capture |
| `public.jpeg` | Yes (images phase) | Phase 13 | Low (ref only) | Medium (blob file) | Thumbnail (256px JPEG) | High (JPEG write-back) | Low (no OCR) | Capture |
| `com.compuserve.gif` | Yes (images phase) | Phase 13 | Low (ref only) | Medium (blob file) | Static thumbnail (first frame) | Medium (GIF write-back) | Low (no OCR) | Capture |
| `public.heic` | Yes (images phase) | Phase 13 | Low (ref only) | Medium (blob file) | Thumbnail (256px JPEG) | High via NSImage write-back | Low (no OCR) | Capture |
| `com.microsoft.bmp` | Optional | Phase 13+ | Low (ref only) | Medium (blob file) | Thumbnail (256px PNG) | Medium | Low (no OCR) | Capture if trivial |

### PDF

| UTI / Type | Should Capture? | Phase | Memory Impact | Disk Impact | Preview Strategy | Pasteback Fidelity | Privacy Risk | Recommendation |
|---|---|---|---|---|---|---|---|---|
| `com.adobe.pdf` | Yes (PDF phase) | Phase 14 | Low (ref only) | Medium-High (blob file) | PDF icon + page count if cheap | High (PDF write-back) | Low | Capture with caps |
| `NSPasteboard.PasteboardType.pdf` | Yes (PDF phase) | Phase 14 | Low (ref only) | Medium-High (blob file) | PDF icon + page count if cheap | High | Low | Capture with caps |

### Existing (Rich/HTML)

| UTI / Type | Status | Notes |
|---|---|---|
| `public.rtf` | **Implemented** | Phase 10, 1 MB cap |
| `public.html` | **Implemented** | Phase 10, 1 MB cap |
| `public.utf8-plain-text` | **Implemented** | Fallback for all types |

### Files (Existing)

| UTI / Type | Status | Notes |
|---|---|---|
| `public.file-url` | **Implemented** | Phase 9, paths only |
| `NSPasteboard.PasteboardType.fileURL` | **Implemented** | Phase 9 |

### Unknown / Custom Types

| Type | Should Capture? | Phase | Recommendation |
|---|---|---|---|
| App-specific pasteboard types | No (v1) | Never auto | Metadata only in advanced mode |
| Promised files | No (v1) | Deferred | Complex, requires file coordination |
| Finder private types | No (v1) | Never | Not useful for clipboard history |
| `org.nspasteboard.TransientType` | **Skipped** | N/A | Already handled — transient skipping |
| `org.nspasteboard.ConcealedType` | **Skipped** | N/A | Already handled — concealed skipping |
| `org.nspasteboard.AutoGeneratedType` | **Skipped** | N/A | Already handled — auto-gen skipping |
| Rich text with embedded images | No (v1) | Deferred | Would require image extraction from RTF |

---

## 5. Storage Model Options

### Option A: Store Blobs Inside SwiftData

Store binary image/PDF data as `@Attribute(.externalStorage) Data` or direct
`Data` properties in `SavedHistoryEntry`.

**Pros:**
- Single persistence layer — no separate file management.
- SwiftData handles backup/restore automatically.
- Simpler save/delete semantics (one store, one transaction).

**Cons:**
- SwiftData external storage has undocumented size limits and behavior.
- Large blobs (multi-MB images) can degrade SwiftData performance.
- `SavedHistoryEntry` already stores RTF and HTML `Data` — adding more
  optional `Data` fields bloats the schema.
- Clear All Data with SwiftData external storage may leave orphaned files
  depending on SwiftData implementation.
- Backup behavior is opaque — user cannot control blob backup separately
  from metadata.
- **Risk of bloating SwiftData store** — one 25 MB image = 25 MB in the
  store file. Multiple saved images quickly reach 100+ MB.
- Apple recommends against storing large blobs in Core Data / SwiftData
  managed objects.

**Verdict:** ❌ Not recommended for production. Only acceptable for
trivially small images (< 100 KB) which is an unrealistic constraint.

---

### Option B: Store Blobs as Files Under Application Support with SwiftData Metadata

Store blob files separately on disk. SwiftData stores only metadata
(filename, content hash, byte size, UTI, etc.).

**Proposed path:**
```
~/Library/Application Support/com.local.clipboard-manager-all-in-one/
  SavedHistory.store/     ← SwiftData store (existing)
  Blobs/                  ← Saved blob files (new)
    <uuid>.png
    <uuid>.jpg
    <uuid>.pdf
    thumbnails/           ← Thumbnail cache (new)
      <uuid>_thumb.jpg
```

**SwiftData metadata model (proposed additions to `SavedHistoryEntry`):**

| Field | Type | Purpose |
|---|---|---|
| `blobFileName` | `String?` | Filename of saved blob (e.g., `abc123.png`) |
| `blobByteSize` | `Int?` | Byte count of the saved blob |
| `blobUTI` | `String?` | UTI of the blob (e.g., `public.png`) |
| `thumbnailFileName` | `String?` | Filename of thumbnail (e.g., `abc123_thumb.jpg`) |

Existing fields (`richTextData`, `htmlData`) remain unchanged. They store
RTF/HTML inline because those are text representations, not blobs.

**Pros:**
- Blob files are separate from SwiftData — no store bloat.
- User can inspect blob directory via "Reveal Storage Folder".
- Clear All Data can delete the entire `Blobs/` directory atomically.
- Blob files can be excluded from backup independently.
- Thumbnail cache can be regenerated or cleared separately.
- File-level size caps are trivial to enforce (check file size before
  saving).
- Same pattern macOS uses (`~/Library/Containers/...` for sandboxed apps).

**Cons:**
- Two persistence surfaces to maintain consistency between.
- Orphan blob files possible if SwiftData record is deleted but file
  removal fails.
- Must implement file I/O, directory management, and cleanup carefully.
- Backup behavior split: SwiftData store backed up by default, blob files
  need explicit decision.
- More code paths to test.

**Verdict:** ✅ **Recommended.** This is the right architecture for any
non-trivial binary data. The consistency concerns are manageable with
best-effort cleanup and "Missing file" UI state.

---

### Option C: Session-Only Image/Blob Capture, No Persistence

Capture images/PDFs only for the current session. Never persist them to
saved history. Session blob cache under Caches directory, cleaned on quit.

**Pros:**
- Simplest implementation — no saved history integration.
- No persistence privacy concerns.
- No migration needed for `SavedHistoryEntry`.
- Session cache already conceptually designed (though unused today).

**Cons:**
- Users cannot save images/PDFs for later use — significant product
  limitation.
- Saved History stays text/URL/file-reference only — inconsistent with
  Quick Switcher showing image rows.
- User expectation: "I saved this screenshot" → it's gone after restart.
- Feels incomplete.

**Verdict:** ⚠️ Viable as an intermediate step, but not the long-term goal.
Session-only image capture could be Phase 13A, with saved blob persistence
in Phase 13B.

---

### Option D: Defer Arbitrary Blobs; Implement Images and PDFs Only

Only capture image and PDF types. Never capture unknown/custom UTIs.

**Pros:**
- Narrow, well-defined scope.
- Image and PDF pasteboard types are well-documented and stable.
- Fewer edge cases, fewer bugs, less testing.
- Privacy surface is smaller (no risk of capturing app-internal data).

**Cons:**
- Misses some specialized use cases (e.g., color picker data, vector
  graphics).
- May need to be revisited if users request specific types.

**Verdict:** ✅ **Recommended for initial implementation.** Image-only
first (Phase 13), PDF second (Phase 14). Arbitrary blob capture is
explicitly deferred past v1.

---

### Recommended Storage Architecture

**For Phase 13 (Images) and Phase 14 (PDFs):**

```
Option B (file-based blobs + SwiftData metadata)
with
Option D scope (images first, PDF second, no arbitrary blobs)
```

**Key design rules:**

1. Blob files live under `Application Support/<bundle-id>/Blobs/`.
2. Session blobs (unsaved) live under `Caches/<bundle-id>/SessionBlobs/`.
3. SwiftData stores only metadata — never the blob itself.
4. Thumbnails are cached under `Blobs/thumbnails/`.
5. Save = copy from `SessionBlobs/` to `Blobs/` + create SwiftData record.
6. Delete = remove SwiftData record + blob file (best-effort).
7. Clear All Data = delete entire `Blobs/` directory + `SessionBlobs/`
   directory + SwiftData records.
8. All paths are constructed by a single `BlobStore` component — no other
   code constructs blob file paths directly.

---

## 6. Privacy Model

### Core Privacy Rules for Image/PDF/Blob Capture

1. **No automatic disk persistence for unsaved images/PDFs/blobs.**
   Session-only capture. Items stay in memory (with optional session cache
   blobs under `~/Library/Caches/` that are cleaned on quit).

2. **Explicit save required.** Images/PDFs are only persisted to
   `Application Support/Blobs/` when the user clicks the star (or presses
   Cmd+S) in the Quick Switcher.

3. **Exact storage path disclosed.** Onboarding and Preferences must show
   the full path to blob storage.

4. **Local-only storage.** No network upload, no cloud sync, no iCloud.

5. **No network upload.** The app contains no networking code. This is
   auditable in source.

6. **No OCR.** The app does not extract text from images. No Optical
   Character Recognition of any kind.

7. **No image analysis.** No object detection, face detection, scene
   classification, or content recognition.

8. **No metadata extraction beyond basic byte size/type/UTI.** No EXIF
   reading, no GPS extraction, no creation-date extraction from images.

9. **No secure deletion guarantee.** Blob files are deleted via standard
   `FileManager.removeItem(at:)`. Deleted files may remain recoverable
   through file system snapshots, Time Machine backups, SSD wear leveling,
   or forensic tools.

10. **Clear All Data deletes metadata and blob files best-effort.**
    `Blobs/` directory is removed entirely. SwiftData records are deleted.
    Session cache is cleared. No forensic wipe is guaranteed.

11. **Deleted files may remain recoverable on disk.** This is disclosed
    in the privacy notice.

12. **FileVault / macOS account protections only.** Blob files are
    protected by the same mechanisms as all user files under
    `~/Library/Application Support/`.

13. **User-facing warnings for large saved items.** When saving an image
    or PDF approaching the size cap, show a non-blocking warning.

14. **Image/PDF capture is opt-in.** The default capture mode remains
    "Text + URLs." Users must explicitly enable "All Supported" (or a new
    "Text + URLs + Images" mode) to capture images/PDFs.

### Proposed Onboarding / Privacy Copy

The following copy would be added to `OnboardingView` when image/PDF
capture is implemented:

```
• captures images and PDFs when "All Supported" mode is enabled
• image and PDF blobs are stored temporarily in a session cache
  and deleted when you quit the app or clear the session
• saved images and PDFs are stored on disk as files, not
  embedded in the database
• saved blobs are stored at ~/Library/Application Support/
  com.local.clipboard-manager-all-in-one/Blobs/
• no text is extracted from images (no OCR)
• no image analysis or metadata extraction is performed
• Clear All Data deletes all blob files but does not guarantee
  secure deletion
• large images and PDFs may be skipped if they exceed the
  size limit (shown in Preferences)
```

The existing privacy notice bullet point:
```
• no images, PDFs, or arbitrary blob data are captured
```
Would be updated to:
```
• images and PDFs are captured only when "All Supported" mode
  is enabled (off by default)
```

---

## 7. UX Model

### 7.1 Quick Switcher

**Image rows:**
- Show a thumbnail (256px max dimension, JPEG for photos, PNG for
  screenshots) on the left side of the row.
- If thumbnail is not available (still generating, or missing file), show
  a generic image icon (`photo` SF Symbol).
- Row title: "Image" + dimensions if cheaply available (e.g.,
  "Image — 1200×800").
- Row subtitle: source app + relative timestamp.
- Row icon: `photo` SF Symbol (when thumbnail absent) or the thumbnail
  itself at ~32×32 in the row.
- **Click:** copies the image to the pasteboard (Copy Only) or pastes it
  (Automatic Paste).
- **Star:** saves the image to Saved History.
- **Search:** searchable by source app name, type ("image"), and optional
  filename if the image came from a file copy. NOT searchable by image
  content (no OCR).

**PDF rows:**
- Show a PDF icon (`doc.richtext` or a custom PDF symbol).
- Row title: "PDF" + page count if cheaply available (e.g.,
  "PDF — 3 pages").
- Row subtitle: file size + source app.
- No in-row preview (full PDF rendering is expensive).
- **Search:** searchable by source app, type ("pdf"), and filename if
  available. NOT searchable by PDF text content in initial phase.

**Unknown blob rows:**
- Should NOT exist in v1. If an unsupported type is on the pasteboard,
  it is silently skipped (current behavior).

**Footer hints:**
- Unchanged from current behavior: "Click item to copy • Click star to
  save • ⌘S saves selected".
- When image/PDF is in the list, no special footer hint is needed.

### 7.2 Saved History

**Blob rows (image/PDF):**
- Show type icon (photo for image, doc for PDF).
- Show type label ("Image" / "PDF").
- Show size (e.g., "2.4 MB").
- Show saved date.
- Show source app if known.

**Actions:**
- **Copy:** writes the original blob data back to the pasteboard.
- **Paste:** (if Automatic Paste + Accessibility) pastes into previous app.
- **Delete:** removes SwiftData record + deletes blob file (best-effort).
  If blob file deletion fails, record is still removed. The file becomes
  orphaned (acceptable for v1).
- **Clear Saved History:** deletes all SwiftData records + removes all
  blob files (best-effort).
- **Clear All Data:** deletes entire `Blobs/` directory.

**Missing file state:**
- If a saved blob's file is missing (e.g., user manually deleted it from
  Finder), show "Missing file" in the row subtitle.
- Copy/Paste is disabled for missing-file items.
- Delete still works (removes the orphaned SwiftData record).

### 7.3 Preferences

**New in Saved History section:**
- Show "Saved blob storage" (total size of `Blobs/` directory).
- Button: "Reveal Storage Folder" — opens `Blobs/` in Finder.
- Read-only display of storage caps:
  - "Per-item image limit: 25 MB"
  - "Per-item PDF limit: 25 MB"
  - "Total saved blob warning: 250 MB"
- Warning text when approaching storage limit:
  "Saved blob storage is approaching the limit (X of 250 MB used)."

**New in Capture section:**
- Capture mode picker extended (or a separate toggle):
  - "Text + URLs" (default)
  - "Text + URLs + Images"
  - "All Supported" (includes PDFs)
  - "Paused"
- When "All Supported" is selected, show an inline privacy reminder:
  "Images and PDFs will be captured as temporary blobs. Saved items are
  stored as files on disk."

### 7.4 Menu Bar

- Session count includes images/PDFs.
- "Session: 5 items (3 text, 2 images)" or simplified "Session: 5 items".
- Saved count includes blob items.
- No other menu bar changes.

---

## 8. Saved History Model

### Proposed `SavedHistoryEntry` Extensions

The existing `SavedHistoryEntry` model gains optional fields for blob
metadata. No existing fields are removed or changed.

```swift
// Proposed additions (NOT implemented in Phase 12):

// Blob metadata — only populated for image/PDF entries.
// nil for plain text/URL/file-reference/rich text/HTML entries.
var blobFileName: String?       // e.g., "abc123.png"
var blobByteSize: Int?          // byte count of the saved blob
var blobUTI: String?            // e.g., "public.png"
var thumbnailFileName: String?  // e.g., "abc123_thumb.jpg"
```

**Migration:**
- Existing saved records have `nil` for these new optional fields.
- No migration needed — optional fields default to `nil`.
- The `iconName` computed property already handles `.image` and `.pdf`
  cases in `ClipboardKind`.

**Kind mapping:**
- `ClipboardKind.image` → `kindRaw = "image"`
- `ClipboardKind.pdf` → `kindRaw = "pdf"`

**Duplicate prevention:**
- Content hash includes SHA-256 of the blob data + kind.
- Same image bytes saved twice = single record.

**Search:**
- `SavedHistoryStore.search(_:)` extended to search by blob kind label
  ("image", "pdf") if blob metadata is present. Not by image content.

---

## 9. Preview / Thumbnail Strategy

### 9.1 Thumbnail Generation

**When:** On capture (in background, non-blocking). Not during row
rendering.

**How:**
- Use `NSImage` to load blob data.
- Resize to fit within 256×256 pixels while preserving aspect ratio.
- Encode as JPEG (quality 0.85) for photos, PNG for screenshots with
  transparency.
- Save thumbnail to `Caches/<bundle-id>/Thumbnails/<uuid>_thumb.jpg`.
- On explicit save, copy thumbnail to `Blobs/thumbnails/<uuid>_thumb.jpg`.

**Fallback:**
- If thumbnail generation fails (corrupt image, unsupported format), show
  generic `photo` SF Symbol icon.
- No error message to user — just the generic icon.

**Cleanup:**
- Session thumbnail cache cleared on quit (part of `SessionBlobs/`).
- Saved thumbnails cleared by Clear Saved History / Clear All Data.
- Orphaned thumbnails cleaned on next launch if corresponding blob is
  missing.

### 9.2 Quick Switcher Row Thumbnail

- Display at 32×32 in the row, same position as current SF Symbol icons.
- `NSImage` loaded from thumbnail file (not full blob).
- Loading is synchronous but thumbnails are small (~10-20 KB) and should
  load in < 1ms from SSD.
- If thumbnail file is missing, fall back to generic icon.

### 9.3 No Full Image Viewer in v1

- Clicking an image row in Quick Switcher performs the primary action
  (copy/paste). It does NOT open a full preview.
- A full image viewer (Quick Look or in-app) is deferred past v1.
- Saved History rows also do not show full preview — only metadata.

---

## 10. Pasteback Strategy

### 10.1 Image Pasteback

When the user copies/pastes an image entry:

1. Read the blob data from the blob file (session cache or saved blob).
2. Write to `NSPasteboard.general`:
   - Primary: the original representation type (TIFF for TIFF, PNG for
     PNG, etc.).
   - Fallback: TIFF (`NSPasteboard.PasteboardType.tiff`) — the universal
     image interchange format on macOS. `NSImage` can produce TIFF from
     any supported format.
3. Clear the existing pasteboard contents first.
4. Also write a plain text fallback: "[Image]" or "[Image — 1200×800]".

**No lossy conversion** unless the original format is not writable. TIFF
fallback preserves full quality.

**Multiple representations:**
- If the pasteboard had both TIFF and PNG originally, and both were
  captured, write both back. (Phase 13 initially captures only one
  representation — the highest quality one.)

### 10.2 PDF Pasteback

1. Read the PDF blob data.
2. Write to `NSPasteboard.general` as `NSPasteboard.PasteboardType.pdf`.
3. Also write a plain text fallback: "[PDF — 3 pages]" or "[PDF]".

### 10.3 Automatic Paste

- Automatic Paste uses the same `PasteboardWriter` path as Copy Only.
- After writing to the pasteboard, `PasteController` posts Cmd+V via
  CGEvent.
- Target app compatibility for image/PDF paste depends on the app.
- If pasteback fails (CGEvent post returns false or previous app
  unavailable), leave item on pasteboard. Fall back to copy-only message.

### 10.4 File References vs. Blobs

- File references (Phase 9) remain separate from image/PDF blobs.
- If the user copies an image file in Finder, the file reference is
  captured (current behavior — paths only).
- If the user copies the image content (e.g., from Preview's Edit > Copy),
  the image blob is captured (future behavior).
- These are two separate entries in the Quick Switcher.
- No cross-linking between file references and image blobs.

### 10.5 Pasteback Error Handling

If pasteback fails:
- Show "Cannot paste this item into target app" message in the footer.
- Leave the item on the pasteboard as best-effort.
- Do NOT show a modal alert.

---

## 11. Hashing / Dedup Strategy

### 11.1 Blob Content Hash

```swift
func computeBlobHash(blobData: Data, kind: ClipboardKind) -> String {
    var hasher = SHA256()
    hasher.update(data: Data(kind.rawValue.utf8))
    hasher.update(data: blobData)
    let digest = hasher.finalize()
    return digest.map { String(format: "%02x", $0) }.joined()
}
```

- Hash = SHA-256(kind.rawValue + blob bytes).
- Includes the kind so an image and a PDF with the same raw bytes (unlikely
  but possible) do NOT deduplicate against each other.
- Thumbnail hash is NOT used for dedup identity — only the full blob hash
  matters.

### 11.2 Dedup Semantics

- Same image bytes copied twice → deduplicated (one entry in session).
- Different encodings of the same visual image (e.g., PNG vs JPEG) may
  NOT deduplicate. This is acceptable for v1 — content-aware dedup
  (perceptual hashing) is a v2 feature.
- Current "dedupe most recent entry only" behavior remains unless changed
  later.
- Saved history duplicate prevention by content hash (already implemented
  for text — same `contentHash` field works for blob hashes).

---

## 12. Limits and Guardrails

### 12.1 Proposed Defaults

| Limit | Default | Rationale |
|---|---|---|
| Max single captured image size (session) | 10 MB | Covers most screenshots and photos. 4K screenshots ~5-8 MB. |
| Max single captured PDF size (session) | 10 MB | Typical PDFs under 10 MB. Large scanned PDFs exceed this — documented limitation. |
| Max single saved image/PDF size | 25 MB | Explicit save implies user intent. 25 MB is generous but prevents accidental multi-hundred-MB saves. |
| Max session blob memory | N/A | Session blobs are written to cache files, not held in memory. Only metadata + reference stays in memory. |
| Max total saved blob storage (warning) | 250 MB | Non-blocking warning. User can clear or manage. |
| Max total saved blob storage (hard stop) | None (v1) | No hard stop in v1 — only warnings. Prevents data loss scenarios. |
| Max thumbnail dimension | 256 px | Small enough for row display, large enough to be recognizable. |
| Thumbnail format | JPEG (quality 0.85) | Good quality-to-size ratio. ~10-20 KB per thumbnail. |
| Per-item in-memory Data threshold | 100 KB | Images smaller than 100 KB stay in-memory as Data. Larger go to session cache file. |

### 12.2 Behavior When Limits Are Exceeded

**Capture time (session):**
- Image > 10 MB: store as `omitted(reason: .exceedsSizeLimit)`. Do not
  capture blob. Show preview: "Image too large (> 10 MB)".
- PDF > 10 MB: same as above.
- No modal alert. Item appears in session as "skipped" entry with metadata
  only.

**Save time (explicit save):**
- Saved blob > 25 MB: show warning: "This item is X MB — saved blobs over
  25 MB are not stored. The item will be saved as metadata only." Offer
  Cancel/Save Metadata Only.

**Storage warning (total saved blobs):**
- When `Blobs/` directory size exceeds 250 MB, show warning in Preferences
  and Saved History footer.
- "Saved blob storage is using X MB. Review Saved History to free space."
- No automatic deletion. User must manually clear.

### 12.3 Storage Inspector Changes

`StorageInspector` would gain:
- `blobDirectorySize(at:)` — size of `Blobs/` directory.
- `thumbnailDirectorySize(at:)` — size of `Blobs/thumbnails/`.
- `sessionBlobDirectorySize(at:)` — size of `Caches/<bundle-id>/SessionBlobs/`.
- `totalBlobStorageStatus()` — combined snapshot including all three.

`StorageStatus` struct would gain:
- `blobDirectorySizeBytes: Int64`
- `formattedBlobDirectorySize: String`

### 12.4 Preferences Display

```
Saved History
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
17 saved items • 45.3 KB on disk

Saved blobs:           2.4 MB   [Reveal]
Warning threshold:     250 MB   (no warning)
Storage path: ~/Library/Application Support/...
```

### 12.5 Clear All Data Behavior

When "Clear All Data" is triggered:
1. Delete all SwiftData records (existing behavior).
2. Remove `Blobs/` directory entirely (new).
3. Remove `SessionBlobs/` directory entirely (new — session cache cleanup).
4. Recreate empty `Blobs/` and `SessionBlobs/` directories.
5. Do NOT guarantee secure wipe (existing disclaimer applies).

---

## 13. Migration Strategy

### 13.1 Existing Records

- All existing `SavedHistoryEntry` records remain valid and unchanged.
- New optional fields (`blobFileName`, `blobByteSize`, `blobUTI`,
  `thumbnailFileName`) default to `nil` for existing records.
- No migration code needed — SwiftData handles new optional properties
  with nil defaults.

### 13.2 New Directories

- `Blobs/` directory created lazily on first image/PDF save.
- `Blobs/thumbnails/` created lazily on first thumbnail generation.
- `SessionBlobs/` directory created lazily on first image/PDF capture
  (if not already existing).
- `AppDirectories` already provides the `applicationSupportURL` and
  `cachesURL` — extensions for `blobsURL` and `sessionBlobsURL` would be
  added.

### 13.3 Missing Blob File Handling

- If a saved record references a blob file that does not exist (user
  manually deleted it, or file system error):
  - Row shows "Missing file" subtitle.
  - Copy/Paste buttons disabled for that row.
  - Delete button still works (removes the orphan record).
  - No crash, no error alert — graceful degradation.

### 13.4 Backup / Restore

- `Blobs/` directory under Application Support is backed up by Time
  Machine (default macOS behavior).
- `SessionBlobs/` under Caches is excluded from backup (existing pattern).
- If the user restores from backup, blob files and SwiftData store are
  restored together.
- If only one is restored (e.g., SwiftData store restored but `Blobs/` is
  missing), the "Missing file" state handles it gracefully.

### 13.5 Version Compatibility

- The app with image/PDF support can read a SwiftData store created by an
  older version (all new fields are optional).
- An older version of the app reading a store with blob metadata:
  - The new optional fields are ignored.
  - The old app won't show image/PDF rows (it doesn't know how).
  - No crash, no data loss.

---

## 14. Testing Strategy

### 14.1 Unit Tests

**Type Detection Tests:**
- `PasteboardReader` detects TIFF, PNG, JPEG, GIF, HEIC, PDF types.
- `hasImageType()` returns true for image pasteboard types.
- `hasPDFType()` returns true for PDF pasteboard types.
- `readImageData()` returns Data for image types.
- `readPDFData()` returns Data for PDF type.

**Size Cap Tests:**
- Image under 10 MB → captured normally.
- Image over 10 MB → stored as `omitted(reason: .exceedsSizeLimit)`.
- PDF under 10 MB → captured normally.
- PDF over 10 MB → stored as `omitted(reason: .exceedsSizeLimit)`.
- Exact boundary (10 MB = 10,485,760 bytes) → captured (≤ comparison).

**Hash Computation Tests:**
- Same image bytes → same hash.
- Different image bytes → different hash.
- Same PDF bytes → same hash.
- Different encodings of same visual content → may differ (documented
  limitation).
- Kind included in hash: PNG vs PDF with same bytes → different hash.

**Blob File Write/Delete Tests:**
- Write blob to session cache → file exists at expected path.
- Delete session blob → file removed.
- Copy session blob to saved blob → saved file exists.
- Delete saved blob → file removed.
- Clear all session blobs → directory empty.
- Clear all saved blobs → directory empty.

**Missing Blob Handling Tests:**
- Saved record with missing blob file → "Missing file" state.
- Copy/Paste on missing-file entry → disabled or fallback message.
- Delete on missing-file entry → record removed, no crash.

**Storage Inspector Tests:**
- `blobDirectorySize` returns correct size for existing blobs.
- `blobDirectorySize` returns 0 for empty/missing directory.
- `totalBlobStorageStatus` aggregates correctly.

**Clear All Data Tests:**
- Clear All Data removes all blob files.
- Clear All Data removes all session cache blobs.
- Clear All Data resets blob storage counters.

**Saved History Metadata Tests:**
- Save image entry → `SavedHistoryEntry` has `blobFileName`, `blobUTI`,
  `blobByteSize` populated.
- Save text entry → blob fields are nil.
- Fetch saved image → `kind` returns `.image`.
- Search for "image" → matches image entries.

**Pasteboard Writer Tests:**
- Write image to pasteboard → TIFF representation present.
- Write PDF to pasteboard → PDF representation present.
- Write image without blob file → plain text fallback "[Image]" written.
- Write PDF without blob file → plain text fallback "[PDF]" written.

**OmissionReason Tests:**
- `exceedsSizeLimit` reason for oversized images/PDFs.
- `unsupportedType` reason for unknown blob types (if ever captured).

### 14.2 Manual QA

**Image Capture:**
- [ ] Copy image from Preview (Edit > Copy / Cmd+C)
- [ ] Take screenshot (Cmd+Shift+Ctrl+4) — copies to clipboard
- [ ] Copy image from Safari (right-click > Copy Image)
- [ ] Copy image from Photos app (if available)
- [ ] Verify image appears in Quick Switcher with thumbnail
- [ ] Verify image does NOT appear if "Text + URLs" mode is selected
- [ ] Copy same image twice — verify dedup (one entry)

**PDF Capture:**
- [ ] Open PDF in Preview, Select All, Copy (Cmd+C)
- [ ] Verify PDF appears in Quick Switcher with PDF icon
- [ ] Copy PDF from Safari (link to PDF → copy)
- [ ] Verify PDF size shown in row subtitle

**Pasteback:**
- [ ] Copy image, paste into TextEdit (rich text document) — image appears
- [ ] Copy image, paste into Notes — image appears
- [ ] Copy image, paste into Mail — image appears
- [ ] Copy image, paste into Slack/Discord (if available) — image appears
- [ ] Copy PDF, paste into Finder — PDF file created
- [ ] Copy PDF, paste into Mail — PDF attachment
- [ ] Copy image, paste into plain-text-only app — "[Image]" text appears

**Save / Persistence:**
- [ ] Save image from Quick Switcher
- [ ] Quit and relaunch
- [ ] Open Saved History — saved image appears
- [ ] Copy saved image — pastes correctly
- [ ] Delete saved image — removed from history, blob file deleted
- [ ] Verify blob file exists in `Blobs/` for saved items
- [ ] Verify no blob file in `Application Support` for unsaved items

**Clear All Data:**
- [ ] Save an image or PDF
- [ ] Trigger Clear All Data
- [ ] Verify `Blobs/` directory is empty/removed
- [ ] Verify saved history is empty
- [ ] Verify session cache is empty

**Storage Warning:**
- [ ] Save multiple large images to approach 250 MB
- [ ] Verify warning appears in Preferences
- [ ] Warning does not block capture or saving

**Large Image Rejection:**
- [ ] Copy image > 10 MB to clipboard
- [ ] Verify image is skipped with size-limit metadata only
- [ ] No crash, no hang, no blocking alert

**Privacy QA:**
- [ ] Verify no OCR text appears for image entries
- [ ] Verify no network activity during image/PDF capture (monitor with
  Little Snitch / Network Monitor if available)
- [ ] Verify no automatic disk persistence for unsaved images
- [ ] Verify images only persist after explicit save
- [ ] Verify privacy notice mentions image/PDF capture and storage
- [ ] Verify no EXIF/GPS metadata extraction

### 14.3 Performance QA
- [ ] Copy 50 images rapidly — no UI hang, no memory spike
- [ ] Quick Switcher opens in < 200ms with 100 mixed entries (text +
  images)
- [ ] Thumbnail generation does not block the main thread
- [ ] Session cache stays within size bounds after many captures

---

## 15. Risks and Mitigations

| Risk | Severity | Mitigation |
|---|---|---|
| **Memory pressure from large images** | High | Session image cap (10 MB). Write to cache file immediately, don't hold Data in memory. Only metadata in session store. |
| **SwiftData bloat from inline Data** | High | Never store blobs in SwiftData. Use file-based storage (Option B). |
| **Orphan blob files on crash** | Medium | Cleanup `SessionBlobs/` on next launch. Accept orphan saved blobs as best-effort. |
| **User confusion about image persistence** | Medium | Clear UI: "Saved" star indicator, Saved History shows blob storage size, privacy notice explains session vs saved. |
| **Pasteback fidelity varies by target app** | Medium | Write TIFF + original format. Document limitations. Plain text "[Image]" fallback. |
| **Thumbnail generation performance** | Medium | Generate in background. Small size (256px). Cache aggressively. Lazy load in UI. |
| **Disk space exhaustion from many saved blobs** | Low | 250 MB warning threshold. No hard stop — user must act. Documented limitation. |
| **Privacy: unintended OCR or analysis** | High | Explicitly exclude all ML/AI frameworks. Code audit verifies no Vision, Core ML, Natural Language, or similar frameworks used on blob data. |
| **macOS 15.4+ pasteboard privacy prompts** | Low | Same as existing text capture — handled by `PasteboardAccessController`. Image/PDF reads use same safe-read pattern. |
| **Format conversion quality loss** | Low | Preserve original format when possible. TIFF as universal fallback (lossless). |
| **Accessibility impact on image pasteback** | Low | Image pasteback does not need additional Accessibility beyond what Automatic Paste already requires. |
| **Test maintenance burden** | Medium | New test suites are additive. Existing 488 tests must continue to pass. |

---

## 16. Recommended Implementation Phases

### Phase 13: Image Capture (Recommended Next Implementation)

**Scope:**
- Add `readImageData()` to `PasteboardReader` (TIFF, PNG, JPEG).
- Add image type detection (`hasImageType()`).
- Extend `ClipboardCapturePlanner` with `.image` candidate.
- Create `BlobStore` component (directory management, file write/read/
  delete, size enforcement).
- Extend `ClipboardNormalizer` with `makeImageEntry()`.
- Add thumbnail generation (background, 256px, JPEG/PNG).
- Extend `PasteboardWriter` with `writeImage()`.
- Extend `SavedHistoryEntry` with optional blob metadata fields.
- Extend `SavedHistoryStore` with blob-aware save/delete/clear.
- Update `QuickSwitcherView` row to show image thumbnails.
- Update `SavedHistoryView` row to show image metadata.
- Update `StorageInspector` with blob directory sizing.
- Update `OnboardingView` privacy copy.
- Add capture mode: "Text + URLs + Images".
- Unit tests: ~80 new tests.
- Manual QA: image capture + pasteback + save + clear.

**Not in Phase 13:**
- PDF capture
- HEIC/GIF/BMP support (TIFF/PNG/JPEG only)
- Arbitrary blob capture
- Full image viewer

### Phase 14: PDF Capture

**Scope:**
- Add `readPDFData()` to `PasteboardReader`.
- Add PDF type detection (`hasPDFType()`).
- Extend `ClipboardCapturePlanner` with `.pdf` candidate.
- Extend `ClipboardNormalizer` with `makePDFEntry()`.
- Extend `PasteboardWriter` with `writePDF()`.
- PDF icon in Quick Switcher and Saved History (no thumbnail — PDF icon
  only).
- Page count extraction (via `CGPDFDocument`, cheap — only if < 100ms).
- Update capture mode: "All Supported" (includes PDFs).
- Unit tests: ~40 new tests.
- Manual QA: PDF capture + pasteback + save + clear.

**Not in Phase 14:**
- PDF text extraction for search
- PDF thumbnail rendering
- Arbitrary blob capture

### Phase 15: Polish and Advanced

**Scope (deferred, not committed):**
- HEIC, GIF, BMP image format support.
- `StorageInspector` blob storage warnings in Preferences.
- Storage size warning in Saved History footer.
- "Reveal Storage Folder" button in Preferences.
- Per-image dimension display (width × height).
- GIF animation preview (first frame only).
- Missing-file reconciliation on launch.
- `PasteboardDiagnostics` extended with image/PDF fields.

### Phase 16: Arbitrary Blob Capture (Conditional, v2+)

Only if user demand is strong:

- Opt-in "Capture All Types" advanced mode.
- Metadata-only capture by default.
- Optional raw data capture with explicit size caps.
- Never automatic.

---

## 17. Final Recommendation

### Summary

**Implement image capture in a future phase (Phase 13), defer PDF and
arbitrary blob capture, and never store blobs inside SwiftData.**

### Key Decisions

| Decision | Recommendation | Rationale |
|---|---|---|
| **Implement now?** | **No.** Design only in Phase 12. | Current text-only capture is stable. Image/PDF support is a significant feature with privacy and storage implications. Design thoroughly before implementing. |
| **Storage model** | **Option B:** File-based blobs + SwiftData metadata. | Prevents SwiftData bloat. Clear separation of concerns. User-inspectable. |
| **Image scope** | **Phase 13:** TIFF, PNG, JPEG only. | Covers > 95% of real-world clipboard image use. HEIC/GIF/BMP deferred. |
| **PDF scope** | **Phase 14:** After images are stable. | PDFs are less common on clipboard than images. |
| **Arbitrary blobs** | **Never auto.** Opt-in only in v2+ if demanded. | Privacy risk too high for unknown types. |
| **Privacy** | No OCR, no analysis, no metadata extraction, explicit save only, session cache under Caches, saved blobs under Application Support. | Consistent with existing privacy model. |
| **Size caps** | 10 MB session, 25 MB saved, 250 MB total warning. | Conservative defaults that handle real-world use cases. |
| **Thumbnails** | 256px JPEG/PNG, generated in background, cached. | Good balance of visual quality and performance. |
| **Pasteback** | Original format + TIFF fallback for images, PDF native for PDFs. | Max compatibility with target apps. |

### What Is NOT Recommended

- Do NOT store blobs inline in SwiftData `Data` fields.
- Do NOT implement automatic blob capture (must be opt-in).
- Do NOT perform OCR or image analysis.
- Do NOT capture arbitrary unknown pasteboard types.
- Do NOT ship image/PDF support without updated privacy copy.
- Do NOT claim secure deletion of blob files.
- Do NOT implement now — this is a design document, not implementation.

### Preconditions for Implementation

Before Phase 13 implementation begins:

1. ✅ Phase 12 design document reviewed and approved.
2. ✅ Phase 12 design review checklist completed.
3. ✅ All 488 existing tests pass.
4. ✅ Current alpha is stable (no P0/P1 bugs).
5. ✅ Storage model (Option B) agreed upon.
6. ✅ Privacy copy reviewed.
7. ✅ Manual QA templates prepared.

---

## Appendix A: Affected Files Summary

### New Files (to be created in Phase 13+)

| File | Purpose |
|---|---|
| `Sources/.../BlobStore.swift` | Blob file I/O, directory management, size enforcement |
| `Sources/.../ThumbnailGenerator.swift` | Background thumbnail generation from image data |

### Modified Files (to be changed in Phase 13+)

| File | Change |
|---|---|
| `PasteboardReader.swift` | Add `hasImageType()`, `readImageData()`, `hasPDFType()`, `readPDFData()` |
| `PasteboardAccessController.swift` | Add `safeReadImageData()`, `safeReadPDFData()` |
| `ClipboardCapturePlanner.swift` | Add `.image` and `.pdf` candidates, image/PDF size cap checks |
| `ClipboardNormalizer.swift` | Add `makeImageEntry()`, `makePDFEntry()`, blob hash computation |
| `PasteboardWriter.swift` | Add `writeImage()`, `writePDF()` |
| `SavedHistoryEntry.swift` | Add `blobFileName`, `blobByteSize`, `blobUTI`, `thumbnailFileName` |
| `SavedHistoryStore.swift` | Blob-aware save/delete/clear, search by blob kind |
| `StorageInspector.swift` | Blob directory sizing, blob storage status |
| `QuickSwitcherView.swift` | Image thumbnail rows, PDF icon rows |
| `SavedHistoryView.swift` | Image/PDF metadata rows, missing-file state |
| `OnboardingView.swift` | Updated privacy copy for image/PDF capture |
| `PreferencesView.swift` | Capture mode picker, blob storage display |
| `PreferencesViewModel.swift` | Blob storage size, warning state |
| `AppCoordinator.swift` | Blob-aware clear/save routing |
| `ClipboardMonitor.swift` | Image/PDF read + capture planning |
| `AppDirectories.swift` | `blobsURL`, `sessionBlobsURL` computed properties |
| `PasteboardDiagnostics.swift` | Image/PDF type flags in diagnostics |

### Existing Files NOT Changed

| File | Reason |
|---|---|
| `SessionHistoryStore.swift` | Session store remains metadata-only; blob refs are handled by `BlobStore` |
| `DeduplicationEngine.swift` | Content hash comparison is format-agnostic |
| `SearchService.swift` | In-memory search is format-agnostic |
| `MenuBarController.swift` | No display changes needed for image/PDF |
| `ShortcutManager.swift` | Unchanged |
| `LoginItemManager.swift` | Unchanged |
| `AccessibilityPermissionController.swift` | Unchanged |
| `PasteController.swift` | Unchanged (uses `PasteboardWriter` which is extended) |
| `ExcludedAppsView.swift` | Unchanged |
| `SettingsManager.swift` | New UserDefaults keys for capture mode, but no schema changes |
| `KeyboardEventPoster.swift` | Unchanged |
| `FormattedTextExtractor.swift` | Unchanged (image/PDF have no text extraction) |
| `CapturePolicy.swift` | Unchanged |
| `FloatingPanelController.swift` | Unchanged |
| `OnboardingWindowController.swift` | Unchanged |
| `SavedHistoryWindowController.swift` | Unchanged |
| `PreferencesWindowController.swift` | Unchanged |
| `ExcludedAppsWindowController.swift` | Unchanged |
| `ShortcutRecorderView.swift` | Unchanged |
| `ShortcutValidator.swift` | Unchanged |
| `ShortcutDisplayFormatter.swift` | Unchanged |

---

## Appendix B: Pasteboard Type Constants Reference

### Apple-Defined Pasteboard Types for Images

```swift
// NSPasteboard.PasteboardType constants
.tiff        // public.tiff — universal image interchange
.png         // public.png — PNG (macOS 10.6+)

// UTType identifiers (use with NSPasteboard.PasteboardType(rawValue:))
"public.tiff"
"public.png"
"public.jpeg"
"com.compuserve.gif"
"public.heic"
"public.heif"
"com.microsoft.bmp"
```

### Apple-Defined Pasteboard Types for PDF

```swift
// NSPasteboard.PasteboardType constants
.pdf         // com.adobe.pdf (macOS 10.4+)

// UTType identifiers
"com.adobe.pdf"
```

### Type Detection Strategy

```swift
func isImageType(_ type: NSPasteboard.PasteboardType) -> Bool {
    let imageUTIs: Set<String> = [
        "public.tiff",
        "public.png",
        "public.jpeg",
        "com.compuserve.gif",
        "public.heic",
        "public.heif",
        "com.microsoft.bmp"
    ]
    return imageUTIs.contains(type.rawValue)
        || type == .tiff
        || type == .png
}

func isPDFType(_ type: NSPasteboard.PasteboardType) -> Bool {
    type == .pdf
        || type.rawValue == "com.adobe.pdf"
}
```

---

*End of Phase 12 Design Document*
