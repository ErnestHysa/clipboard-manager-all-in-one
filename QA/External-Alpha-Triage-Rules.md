# External Alpha Triage Rules

**Phase 17 — External Alpha Feedback & Bug-Fix Triage**

These rules classify every bug report and feedback item into severity levels. Only P0 (release-blocking) and P1 (high-priority) issues are fixed during Phase 17. P2 and P3 issues are documented and deferred to later phases.

---

## P0 — Release Blocking

The app is fundamentally broken for a significant number of users. A P0 issue blocks the external alpha release or requires an immediate hotfix before further testing.

### Criteria

- **App cannot launch.** The .app bundle crashes, hangs, or fails to start on supported macOS versions (15.0+).
- **App crashes repeatedly.** A reproducible crash during normal use (not an edge case triggered by exotic hardware or configuration).
- **Data loss in Saved History.** Saved items disappear, are corrupted, or become inaccessible through normal use (not through manual filesystem manipulation).
- **Clear All Data corrupts app state.** After clearing, the app is left in an unusable state (crashes, cannot restart capture, default settings are broken).
- **Storage cleanup deletes wrong files.** Orphan cleanup or Clear Saved History deletes files outside the app's storage directory.
- **Clipboard capture completely broken.** No clipboard content is captured under any circumstances.
- **App hangs or causes severe system issue.** App becomes unresponsive for extended periods, causes excessive CPU/memory usage, or interferes with other apps in a way that requires force quit.

### Response

- Fix immediately.
- Add a regression test.
- Update feedback log with commit.
- Re-run full test suite and release verification.

---

## P1 — High Priority

The app has a significant functional defect that makes a core feature unusable for some users, or a privacy promise is violated. A P1 issue should be fixed before sending the app to additional testers.

### Criteria

- **Automatic Paste impossible to recover after permission grant.** Accessibility is granted in System Settings and verified by AXIsProcessTrusted(), but the app still cannot paste (and the user has followed the reset/recovery instructions).
- **Shortcut registration broken.** The global hotkey cannot be registered even with valid presets, or changing the shortcut causes a crash or leaves hotkey in an undefined state.
- **Saved history cannot save/delete.** Explicit save or delete operations fail silently, produce errors, or leave inconsistent state.
- **Image/PDF blobs missing or not cleaned up.** Saved image/PDF items lose their blob files through normal app operations (not manual filesystem intervention), or blobs are not cleaned up when the user deletes the saved item.
- **App exclusions fail before content read.** An excluded app's clipboard content is read and captured despite being on the exclusion list.
- **Privacy promise violated.** The app sends data over the network, auto-persists session data without user action, reads excluded app content, or otherwise violates a stated privacy commitment.
- **Release install flow unusable for technical testers.** The DMG cannot be mounted, the app cannot be launched from /Applications, or the Gatekeeper override instructions do not work on a standard macOS configuration.

### Response

- Fix before sending to additional testers.
- Add a regression test where practical.
- Update feedback log with commit.
- Re-run tests and release verification.

---

## P2 — Medium Priority (Defer)

The app works but has a quality-of-life issue, a visual polish gap, or a limitation that some testers notice.

### Criteria

- **Target-app paste fidelity quirks.** Formatting not preserved perfectly when pasting into specific apps (e.g. rich text formatting differs between TextEdit and Notes).
- **Visual polish.** Layout alignment, spacing, font sizes, color scheme inconsistencies, truncated text at certain window sizes, icon alignment issues.
- **Minor copy issues.** Typos, unclear wording, or inconsistent terminology in UI labels, error messages, or documentation.
- **Unsupported format requests.** Testers request HEIC, GIF, BMP, or arbitrary blob capture.
- **Finder pasteback limitations.** File references do not paste as files in all destination apps (this is a documented limitation).
- **Thumbnails not ideal.** Image/PDF thumbnails could be higher quality, different aspect ratio, or different sizing.
- **Storage chart requests.** Testers want historical trends, graphs, or per-kind storage charts that do not exist yet.

### Response

- Document in the feedback log as `deferred`.
- Do not fix during Phase 17.
- May be addressed in future phases (Phase 18+).

---

## P3 — Low Priority / Future Feature (Defer)

Requests for new capabilities, new capture types, or major architectural changes that are explicitly out of scope for the current product.

### Criteria

- **Future feature requests.** Any feature not in the current scope.
- **HEIC/GIF/BMP capture.** New image format support.
- **OCR.** Text extraction from images.
- **PDF text extraction.** Content extraction from PDFs.
- **Cloud sync.** iCloud or other cloud synchronization.
- **Auto-update.** Sparkle or other update mechanism.
- **Tags/folders/collections.** Organizational features for saved items.
- **Custom themes.** Dark mode toggle beyond system setting, custom color schemes.
- **Multi-paste mode.** Pastes multiple items in sequence.
- **Arbitrary blob capture.** Unknown/private UTI capture.
- **Keyboard shortcut recorder with arbitrary keys.** Beyond the current preset model.
- **Notifications.** System notification integration.
- **Mac App Store distribution.** Sandboxed build, App Store compliance.
- **Import/export.** Data portability features.

### Response

- Document in the feedback log as `deferred`.
- Do not fix or implement during Phase 17.
- May be considered for v1.1 or v2 product planning.

---

## Status Values

| Status | Meaning |
|--------|---------|
| `new` | Reported, not yet triaged. |
| `investigating` | Actively being reproduced and diagnosed. |
| `fixed` | Fix committed. Regression test added. |
| `deferred` | P2/P3 — documented, not fixing in Phase 17. |
| `cannot reproduce` | Unable to reproduce with provided steps. Ask tester for more info. |
| `by design` | Reported behavior is intentional. Explain to tester. |

---

## Triage Workflow

```
Feedback received
       │
       ▼
Enter into External-Alpha-Feedback-Log.md with status: new
       │
       ▼
Classify severity per these rules
       │
       ├─ P0/P1 ──► Investigate → reproduce → fix → test → commit → status: fixed
       │
       └─ P2/P3 ──► Document → status: deferred
```
