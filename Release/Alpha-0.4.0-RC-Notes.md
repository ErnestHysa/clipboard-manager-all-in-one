# Alpha 0.4.0 — Release Candidate Notes

## Status: Release Candidate

This is the **external alpha release candidate**. Phase 16 focused on polish, consistency, and release readiness without adding new features.

## Current Feature Set

- **Clipboard capture:** plain text, URLs, file references, rich text, HTML, images (TIFF/PNG/JPEG), PDFs
- **Quick Switcher:** ⌘⇧V global shortcut, search, keyboard navigation, star-to-save
- **Saved History:** explicit-save only, SwiftData persistence, search, copy/paste/delete
- **Copy Only:** copy to clipboard, user pastes manually
- **Automatic Paste:** copy + Cmd+V to previous app (requires Accessibility)
- **Preferences:** shortcut customization, paste mode, capture toggle, app exclusions
- **Storage dashboard:** disk usage breakdown, blob integrity audit, orphan cleanup
- **Onboarding:** privacy notice on first launch, re-openable
- **Menu bar:** status item with full menu, session/saved/storage counts
- **Privacy:** memory-only session, local-only storage, no networking/analytics/OCR
- **802 tests** passing (0 failures)

## What Changed in Phase 16 (Alpha Polish)

### Menu Bar
- Restructured with clear groups and separators
- "Session:" renamed to "Current Session:"
- Added "Storage: X MB" status line
- Added "Storage Diagnostics…" menu item
- "Quit Clipboard Manager All In One" → "Quit Clipboard Manager"

### Quick Switcher
- Empty state reviewed (already had good copy)
- No-results state offers Saved History search fallback

### Saved History
- Empty state improved: "Save items from the Clipboard History with the star button or ⌘S."
- Search no-results now shows helpful hint text
- "Clear All Saved History" → "Clear All…"

### Preferences
- Removed duplicate buttons (Open Saved History, Open Privacy Notice, Clear All Data)
- Shortcut note improved: suggests ⌘⌥V as alternative
- Storage section no longer duplicates destructive action buttons
- "Open Saved History to Review" → "Review Missing Items…"

### Onboarding
- Body text shortened and organized into Privacy / Capture / Paste sections
- Removed overly technical storage path details (still visible in Preferences)

### Documentation
- Tester packet created with install instructions, workflows, bug report template
- RC notes created
- QA results document created

## Known Limitations

- No HEIC, GIF, or BMP image capture
- No OCR or PDF text extraction
- No cloud sync or auto-update
- Ad-hoc signing means Accessibility may reset on rebuild
- Not notarized by Apple
- No secure deletion guarantee
- SwiftData requires macOS 14+

## QA Status

- **802 tests** passing, 0 failures
- Build succeeds
- Release verification passes
- Local QA install succeeds
- Manual QA checklist in TESTING.md

## Signing / Notarization Status

- **Not notarized** — this is a local development build
- Ad-hoc signed (codesign -s -)
- For distribution to external testers, sign with a Developer ID certificate and notarize

## Readiness for External Alpha Testers

**READY** for technical alpha testers who are comfortable with:
- Installing unsigned/ad-hoc macOS apps
- Granting Accessibility permission (may need re-grant after rebuild)
- Reporting bugs with the provided template
- Understanding that this is alpha software with known limitations

Recommended next phase: **Phase 17 — External Alpha Feedback & Bug Fixes**
