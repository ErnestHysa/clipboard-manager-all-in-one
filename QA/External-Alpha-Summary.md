# External Alpha Summary

**Phase 17 — External Alpha Feedback & Bug-Fix Triage**
**Date:** 2026-06-17
**App:** Clipboard Manager All In One
**Version:** 0.1.0
**Build:** 27
**Git Commit:** To be recorded after Phase 17 commit

---

## Current Status

**External alpha testing has NOT yet begun.** The feedback intake system is being prepared. No external testers have reported results yet. Local QA through Phase 16 has passed.

### Pre-Alpha QA Status

- **802 tests** passing (0 failures)
- **Build** succeeds (build number 27)
- **Release verification** passes
- **Local QA install** succeeds
- **DMG creation** succeeds
- **Signing/notarization** BLOCKED — awaiting Apple Developer ID credentials
- **Ad-hoc signing** only (local builds)

### Current Release Candidate

- **DMG:** `Release/ClipboardManagerAllInOne-0.1.0-27.dmg`
- **SHA-256:** `791e6255cfd1e3f47cc6ce5efdeffe2be363c3ea7475964d14e0568ba38febfb`
- **Build:** 27
- **Signing:** Ad-hoc (local development)

---

## Known Limitations (as of Phase 16)

These limitations are documented and communicated to testers:

- No HEIC, GIF, or BMP image capture (TIFF, PNG, JPEG only)
- No PDF text extraction or OCR
- No image analysis or EXIF metadata extraction
- No cloud sync or iCloud integration
- No auto-update mechanism (Sparkle not integrated)
- No analytics or crash reporting
- No secure deletion guarantee (standard file deletion only)
- Ad-hoc signing — Accessibility permission may need re-granting after rebuild
- Not notarized by Apple (local development build only)
- Saved history requires SwiftData (macOS 14+)
- Finder pasteback is best-effort (file references may not paste as files in all apps)
- PDF pasteback is target-app dependent
- Launch at Login may not work reliably with ad-hoc signed builds

---

## Feedback Intake System

The following documents have been prepared for external alpha feedback:

| Document | Purpose |
|----------|---------|
| `QA/External-Alpha-Feedback-Log.md` | Central log for all feedback items with ID, severity, status tracking |
| `QA/External-Alpha-Bug-Report-Template.md` | Template for testers to submit structured bug reports |
| `QA/External-Alpha-Triage-Rules.md` | Severity classification rules (P0/P1/P2/P3) and response guidelines |
| `QA/External-Alpha-Test-Plan.md` | 30–60 minute guided test workflow + daily use prompt |
| `QA/External-Alpha-Summary.md` | This document — status, decision criteria, next steps |

---

## Decision Criteria

### If P0/P1 issues are found:

→ **Phase 17A — Bug Fixes**

- Fix P0/P1 bugs only.
- Add regression tests for each fix.
- Re-run full test suite and release verification.
- Update feedback log.
- Do NOT add new features, capture types, or product surface.

### If only P2/P3 issues are found:

→ **Defer and continue alpha**

- Document P2/P3 issues in feedback log as `deferred`.
- Continue distributing the existing build to additional testers.
- P2/P3 issues addressed in future phases (Phase 18+).

### If no issues are found after at least 3 testers over 1+ weeks:

→ **Prepare for signed/notarized release when credentials available**

- When Apple Developer ID credentials are obtained, proceed with:
  - Sign with Developer ID Application certificate
  - Notarize with notarytool
  - Staple notarization ticket
  - Full verification with RELEASE_STRICT=1
  - Distribute signed/notarized DMG

### If testers request more image formats (HEIC/GIF/BMP):

→ **Consider format-specific design, NOT arbitrary blob capture**

- Design HEIC/GIF/BMP as separate, clearly scoped capture types.
- Use the same blob storage + SwiftData metadata pattern.
- Do NOT implement arbitrary blob or unknown UTI capture.
- This is a Phase 18+ decision.

---

## Next Steps

1. **Distribute build to external alpha testers** — share the DMG and tester packet.
2. **Collect feedback** — direct testers to the bug report template.
3. **Triage feedback** — enter into feedback log, classify severity.
4. **Fix P0/P1 bugs** if any — follow triage workflow.
5. **Defer P2/P3** — document for future phases.
6. **Prepare Phase 18** when alpha feedback is stable.
