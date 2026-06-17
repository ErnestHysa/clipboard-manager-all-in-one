# Phase 15A — Storage Management QA Results

## Metadata

| Field | Value |
|-------|-------|
| **Tester** | [to fill] |
| **Date** | [to fill] |
| **macOS version** | [to fill] |
| **Mac model** | [to fill] |
| **Apple Silicon / Intel** | [to fill] |
| **App version** | [to fill] |
| **Build number** | [to fill] |
| **Git commit** | [to fill] |
| **Signed / Ad-hoc** | [to fill] |
| **Accessibility granted** | Yes / No |
| **Test summary** | PASS / FAIL / BLOCKED |

---

## 1. Saved Items — Kind Matrix

| Kind | Save | Counts in Dashboard | Delete | Copy | Paste |
|------|------|--------------------|--------|------|-------|
| Plain text | [ ] | [ ] | [ ] | [ ] | [ ] |
| URL | [ ] | [ ] | [ ] | [ ] | [ ] |
| File reference | [ ] | [ ] | [ ] | [ ] | [ ] |
| Rich text | [ ] | [ ] | [ ] | [ ] | [ ] |
| HTML | [ ] | [ ] | [ ] | [ ] | [ ] |
| Image | [ ] | [ ] | [ ] | [ ] | [ ] |
| PDF | [ ] | [ ] | [ ] | [ ] | [ ] |

**Notes:**

---

## 2. Storage Dashboard Accuracy

| Check | Result |
|-------|--------|
| Text/URL/RTF/HTML count correct | [ ] |
| Image count correct | [ ] |
| PDF count correct | [ ] |
| Metadata store size shown | [ ] |
| Image blob size shown | [ ] |
| PDF blob size shown | [ ] |
| Thumbnail size shown | [ ] |
| Orphan blob count shown | [ ] |
| Missing blob count shown | [ ] |
| Total on disk correct | [ ] |
| Refresh updates counts | [ ] |
| Reveal Storage Folder opens expected directory | [ ] |

**Notes:**

---

## 3. Blob Storage Size

| Check | Result |
|-------|--------|
| Blob storage size increases after saving image | [ ] |
| Blob storage size increases after saving PDF | [ ] |
| Blob storage size decreases after deleting saved image/PDF | [ ] |
| Saved History footer reflects blob storage size | [ ] |

**Notes:**

---

## 4. Missing Blob Behavior

| Check | Result |
|-------|--------|
| Missing blob shows missing-file state in Saved History | [ ] |
| Copy does not crash on missing blob | [ ] |
| Paste does not crash on missing blob | [ ] |
| Copy/Paste buttons disabled for missing blob | [ ] |
| Delete removes metadata for missing blob | [ ] |
| Dashboard reports missing blob count | [ ] |
| Diagnostic report mentions missing blob count | [ ] |
| No crash on relaunch | [ ] |

**Notes:**

---

## 5. Orphan Blob Cleanup

| Check | Result |
|-------|--------|
| Orphan count appears in dashboard | [ ] |
| Clean Up Orphan Blobs confirmation shown | [ ] |
| Orphan file deleted after cleanup | [ ] |
| Referenced blobs remain after cleanup | [ ] |
| Saved image/PDF entries still paste after cleanup | [ ] |
| Dashboard updates after cleanup | [ ] |
| Cleanup handles missing Blobs directory | [ ] |
| Cleanup handles undeletable orphan (if tested) | [ ] |
| Cleanup handles nested unexpected files (if applicable) | [ ] |

**Notes:**

---

## 6. Path Safety

| Check | Result |
|-------|--------|
| Relative path with ../ is rejected | [ ] |
| Absolute path is rejected | [ ] |
| Symlink inside Blobs/ pointing outside is not followed/deleted | [ ] |
| Cleanup does not delete outside Application Support | [ ] |
| Invalid saved blob path is reported, not followed | [ ] |
| Missing invalid path does not crash | [ ] |

**Notes:**

---

## 7. Storage Warning Thresholds

| Check | Result |
|-------|--------|
| Normal below 250 MB | [ ] |
| Warning at or above 250 MB | [ ] |
| Critical at or above 1 GB | [ ] |
| Warnings are advisory only | [ ] |
| No automatic deletion occurs | [ ] |
| Preferences shows readable warning | [ ] |
| Saved History footer not too noisy | [ ] |

**Notes:**

---

## 8. Clear Saved History

| Check | Result |
|-------|--------|
| Text saved records removed | [ ] |
| URL saved records removed | [ ] |
| Rich text/HTML saved records removed | [ ] |
| Image saved records removed | [ ] |
| Image blob files removed (best-effort) | [ ] |
| PDF saved records removed | [ ] |
| PDF blob files removed (best-effort) | [ ] |
| Orphan/missing counts update | [ ] |
| Current session unaffected | [ ] |
| Onboarding/settings NOT reset | [ ] |
| App remains usable | [ ] |

**Notes:**

---

## 9. Clear All Data

| Check | Result |
|-------|--------|
| Saved records cleared | [ ] |
| Blobs directory deleted (best-effort) | [ ] |
| Session cleared | [ ] |
| Saved markers reset | [ ] |
| Onboarding reset (shown again) | [ ] |
| Exclusions cleared | [ ] |
| Paste mode reset to Copy Only | [ ] |
| Shortcut reset to default | [ ] |
| Storage dashboard reset | [ ] |
| Capture stops until onboarding acknowledged | [ ] |
| No crash | [ ] |

**Notes:**

---

## 10. Diagnostic Report Privacy

| Check | Result |
|-------|--------|
| Generated date included | [ ] |
| App version/build included | [ ] |
| Storage paths included | [ ] |
| Saved item counts included | [ ] |
| Kind breakdown included | [ ] |
| Metadata store size included | [ ] |
| Blob directory size included | [ ] |
| Image/PDF blob size included | [ ] |
| Missing blob count included | [ ] |
| Orphan blob count included | [ ] |
| Warning level included | [ ] |
| Privacy notes included | [ ] |
| No raw clipboard text contents | [ ] |
| No raw URL contents | [ ] |
| No image/PDF data | [ ] |
| No base64 | [ ] |
| No OCR/text extraction | [ ] |
| No secure deletion claim | [ ] |

**Notes:**

---

## 11. Clear Current Session (Regression)

| Check | Result |
|-------|--------|
| Session items cleared | [ ] |
| Saved blobs NOT deleted | [ ] |
| Saved History unaffected | [ ] |

---

## 12. Regression — All Capture Types

| Type | Session Capture | Quick Switcher Display | Star Save | Saved History Display |
|------|----------------|----------------------|-----------|----------------------|
| Plain text | [ ] | [ ] | [ ] | [ ] |
| URL | [ ] | [ ] | [ ] | [ ] |
| File reference | [ ] | [ ] | [ ] | [ ] |
| Rich text | [ ] | [ ] | [ ] | [ ] |
| HTML | [ ] | [ ] | [ ] | [ ] |
| Image | [ ] | [ ] | [ ] | [ ] |
| PDF | [ ] | [ ] | [ ] | [ ] |

---

## 13. P0/P1 Bugs Found

| ID | Severity | Description | Fixed? |
|----|----------|-------------|--------|
| | | | |

---

## 14. P2 Issues Deferred

| ID | Description | Reason |
|----|-------------|--------|
| P2-1 | Minor visual polish | Deferred |
| P2-2 | Exact byte display mismatch | Deferred |
| P2-3 | Finder pasteback limitations | Deferred |
| P2-4 | Thumbnail visual polish | Deferred |
| P2-5 | Richer storage charts | Deferred |
| P2-6 | Auto-cleanup scheduling | Deferred |
| P2-7 | Per-kind deletion filters | Deferred |

---

## 15. Known Limitations

- No secure deletion guarantee
- No automatic deletion without confirmation
- Storage warnings are advisory only
- Diagnostic report does not include raw clipboard/blob contents
- No OCR or image analysis
- No cloud sync
- No auto-update

---

## 16. Summary

**Overall:** PASS / FAIL / BLOCKED

**Sections passed:**
**Sections failed:**
**Sections blocked:**

**Ready for Phase 16:** Yes / No
