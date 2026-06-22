# Contributing

Thanks for your interest in improving **Clipboard Manager All In One**. This guide covers everything you need to build, test, change, and propose work on the project — and the conventions that keep it healthy over time.

---

## Code of Conduct

Be kind and constructive. Treat everyone with respect. We follow standard open-source community norms: no harassment, no personal attacks, assume good faith.

---

## Project principles (read first)

These principles are load-bearing. Changes that violate them will not be merged:

1. **Local-first, no network.** No networking code, ever. No telemetry, no analytics, no "phone home", no update checker that fetches from the internet. If a feature requires the network, it doesn't belong here.
2. **Privacy by default.** Capture starts only after the user acknowledges the privacy notice. Excluded apps are skipped *before* content is read. Saved history is opt-in.
3. **Zero third-party dependencies.** The SwiftPM package has no dependencies. Use only Apple frameworks (AppKit, SwiftData, Carbon, PDFKit, etc.).
4. **macOS 15+ native.** Use modern APIs (`SMAppService`, `SwiftData`, Carbon hotkeys). The deployment target is macOS 15.
5. **Tests are mandatory.** Every behavior change ships with tests. The suite is the safety net for the principles above.

---

## Prerequisites

- **macOS 15 (Sequoia)** or newer
- **Xcode Command Line Tools**: `xcode-select --install`
- Swift 6.0 toolchain (bundled with recent Xcode)
- `git`

No CocoaPods, Carthage, or SPM dependency resolution is needed — `swift build` works on a clean clone.

---

## Getting the code

```bash
git clone https://github.com/ErnestHysa/clipboard-manager-all-in-one.git
cd clipboard-manager-all-in-one
```

---

## Build & run

```bash
# Build the .app bundle (ad-hoc signed, local-only)
./Scripts/build-app.sh
open .build/ClipboardManagerAllInOne.app

# Or build without bundling:
swift build
.build/debug/ClipboardManagerAllInOne
```

The app appears in the menu bar (no Dock icon). On first launch, acknowledge the privacy notice to start capture.

### Running an unsigned build

Local builds are **ad-hoc signed**. macOS Gatekeeper will flag them if moved to another Mac — that's expected, not a bug. On your own machine they run fine. If macOS blocks a local build:

```bash
xattr -dr com.apple.quarantine /path/to/ClipboardManagerAllInOne.app
```

For stable Accessibility grants during manual QA, install to a stable path:

```bash
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

If the Accessibility toggle gets stuck after a rebuild (it shows enabled but the app says "Permission Needed"):

```bash
./Scripts/dev/reset-accessibility-permission.sh
```

This calls `tccutil reset Accessibility <bundle-id>` — a public, read-only macOS mechanism. It does not edit the TCC database or touch system files.

---

## Testing

The test suite is the contract. **All contributions must keep it green.**

```bash
# Full suite (1000+ tests, runs in ~20s)
swift test

# A single test class
swift test --filter PasteboardWriterTests

# A single test method
swift test --filter PasteboardWriterTests/testImageWrite_canReadObjectForNSImage_returnsTrue
```

### Conventions

- **Framework:** XCTest.
- **Location:** `Tests/ClipboardManagerAllInOneTests/`.
- **Every behavior change gets a test.** If you fix a bug, add a regression test that fails before your fix and passes after.
- **Pasteboard tests use isolated, named `NSPasteboard`s** — never `NSPasteboard.general` — so tests are deterministic and don't leak into the live clipboard.
- **Image/clipboard tests build real, decodable payloads** (real PNG/TIFF bytes via `NSImage`) rather than mocking, so the live `NSImage` decoding pipeline is exercised.
- See [`TESTING.md`](TESTING.md) for the full strategy and patterns.

### Before you push

```bash
swift test                 # all green
swift build                # compiles cleanly
```

Treat any warning you introduce as something to fix, not silence.

---

## Code style

- **Swift.** Match the style of the file you're editing.
- **Access control:** `private` for internals, `internal` (default) for module API, `public` only if the module is a library (it isn't here).
- **Actors:** UI and pasteboard code is `@MainActor`. Keep pasteboard writes on the main actor; data-provider callbacks may run on arbitrary system threads — mark them `nonisolated` and keep them off main-actor state.
- **Comments:** Document *why*, not *what*. The codebase uses extensive doc comments for non-obvious pasteboard/privacy behavior — preserve and extend that style. When you fix a subtle bug, leave a comment explaining the trap so it doesn't come back.
- **No force unwraps** in shipped code (`!`), except in test helpers where a precondition failure is acceptable. Prefer `guard` + early return.
- **No third-party packages.** If you think you need one, open an issue first.

---

## Branching & commits

### Branch from `main`, target `main`

```bash
git checkout main
git pull
git checkout -b <type>/<short-description>
```

Branch naming: `<type>/<description>`

| Type | Use for |
|---|---|
| `fix/` | bug fixes |
| `feat/` | new features |
| `audit/` | investigative / instrumentation work |
| `docs/` | documentation only |
| `test/` | test-only changes |
| `chore/` | tooling, build, cleanup |

Examples: `fix/imgres-root-cause-fileurl-filter`, `feat/heic-support`, `audit/pasteboard-forensics`.

### Commits

- **Small, focused commits.** One logical change each.
- **Write a clear commit message.** First line ≤ 72 chars, imperative mood (`fix(imgres): ...`, not `fixed imgres`).
- **Scope prefix** when helpful: `fix(pasteboard):`, `feat(capture):`, `docs:`, `test:`, `chore(release):`.
- **Explain the *why*** in the body for non-trivial changes — especially pasteboard/privacy behavior, where the reasoning is the most valuable part.

### Keep history clean

- Rebase onto `main` before opening a PR to avoid merge commits when possible.
- Squash "WIP" / "fix typo" commits before merging.
- Don't commit generated artifacts (`.dmg`, `.app`, `Release/staging/`, `.build/`). The `.gitignore` covers these — if you spot a leak, add a rule.

---

## Pull requests

1. **Open an issue first** for anything beyond a small fix or docs change — it avoids wasted work if the direction doesn't fit.
2. **Branch from `main`**, make your changes, keep `swift test` green.
3. **Open a PR** against `main` with:
   - A clear title (scoped, imperative).
   - A description of **what** changed and **why**.
   - For bug fixes: the root cause and how the fix addresses it (not just the symptom).
   - For features: what it does, how to use it, and any privacy/permission implications.
   - Test results (`swift test` output) — paste the summary line.
4. **Link related issues** (`Closes #123`).
5. **Be responsive** to review feedback.

### What reviewers look for

- ✅ Tests cover the new behavior / bug fix.
- ✅ No networking, telemetry, or new dependencies introduced.
- ✅ No force-unwraps or silent failures in shipped code.
- ✅ Privacy properties preserved (capture-after-acknowledgement, skip-before-read, opt-in persistence).
- ✅ Commit history is clean and messages explain the *why*.
- ✅ `swift test` and `swift build` are green.

---

## Architecture orientation

Before making non-trivial changes, read [`ARCHITECTURE.md`](ARCHITECTURE.md). The short version:

```
NSPasteboard.general (changeCount polling)
        │
        ▼
PasteboardAccessController ──► PasteboardReader   (read-only capture)
        │                            │
        │                            ▼
        │                   ClipboardCapturePlanner (pure priority decision)
        │                            │
        ▼                            ▼
ClipboardMonitor ──────────► ClipboardNormalizer  (entry construction)
        │                            │
        │                            ▼
        │                     ClipboardEntry (model)
        │                            │
        ▼                            ▼
SessionStore / SavedHistoryStore   Quick Switcher UI
                                     │
                                     ▼
                            PasteController ──► PasteboardWriter ──► NSPasteboard
```

Key invariants worth knowing:

- **Capture is read-only.** The capture path must never write to the pasteboard. Only `PasteController` → `PasteboardWriter` writes, and only on user-initiated paste-back. (There's a forensic tripwire test that enforces this.)
- **Image capture priority.** Browser image copies carry image bytes + a source URL + text on the same pasteboard. Image must win. (`readFileURLs` must return only genuine `file://` URLs, or a browser image gets mis-captured as a "file reference".)
- **Pasteboard write-back is type-exclusive for images.** When pasting an image back, only image UTIs are declared — no `public.utf8-plain-text` or `public.url` — so target apps can't collapse it to a stale text string.

---

## Release packaging

Release artifacts (signed `.app`, `.dmg`, notarization logs) are **not committed** — they're gitignored. To produce a release:

- **Local unsigned build:** `./Scripts/build-app.sh` (ad-hoc signed, works on your Mac only).
- **Full staged build:** `./Scripts/release/build-release.sh` (runs tests, builds, copies to `Release/staging/`).
- **DMG:** `./Scripts/release/make-dmg.sh`.
- **Verify:** `./Scripts/release/verify-release.sh`.
- **Signed + notarized (publishing):** requires Apple Developer ID credentials. See [`Release/README.md`](Release/README.md) for the full credential-gated flow.

All signing/notarization scripts **fail cleanly with setup instructions** when credentials are missing — they never silently produce misleading signed/notarized claims.

---

## Reporting bugs

Open an issue with:

1. **macOS version** and Mac model (Apple Silicon / Intel).
2. **App version + build** (find in menu bar → *About*, or `./Scripts/release/version-info.sh`).
3. **Steps to reproduce** — be specific. For clipboard bugs, name the *source app* (Safari, Chrome, Finder, Notes…).
4. **Expected vs actual behavior.**
5. **Console output** if relevant (run the app from Terminal to see logs).

For pasteboard/paste bugs, the most useful detail is **which app you copied from** and **which app you pasted into** — pasteboard behavior varies a lot across sources and targets.

### Security & privacy issues

If you find something that could expose user clipboard data or bypass a privacy control, **do not open a public issue**. See the Security section below.

---

## Security policy

- **Report privately** for anything affecting user data confidentiality or privacy-control bypass.
- **No security-through-obscurity claims.** The app's privacy posture is auditable: search the codebase for any networking (`URLSession`, `NWConnection`, sockets) — there is none.

---

## Areas that welcome contributions

- **New capture types** that don't require the network (more image formats, color swatches, etc.).
- **Accessibility** improvements to the Quick Switcher (VoiceOver, Dynamic Type).
- **Test coverage** — especially pasteboard edge cases across source apps.
- **Documentation** clarity and translations.
- **Performance** — the capture pipeline, search indexing, and blob storage.

## Areas that won't be accepted

- Anything that adds networking, telemetry, analytics, or advertising.
- Third-party dependencies.
- Anything that auto-persists clipboard data without explicit user action.
- Capture of arbitrary blobs / unknown UTIs without a clear privacy story.

---

Questions? Open an issue with the `question` label. Happy hacking! 🚀
