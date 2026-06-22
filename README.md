# Clipboard Manager All In One

A native, **local-first** clipboard history manager for macOS. Lives in your menu bar, remembers what you copy, and lets you jump back to anything — without ever touching the network.

> **Privacy by design.** No analytics, no telemetry, no cloud sync, no advertising, no networking code at all. Everything stays on your Mac. The current session is in-memory only and cleared on quit. Saved items live in a local store that you opt into explicitly.

---

## Highlights

- **Menu-bar app** — `LSUIElement` (no Dock icon), stays out of your way.
- **Global Quick Switcher** — invoke near your cursor with <kbd>Cmd</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd> (customizable).
- **Rich capture** — plain text, URLs, file references (Finder copies), rich text (RTF), HTML, **images** (TIFF/PNG/JPEG), and **PDFs**.
- **Two paste modes** — *Copy Only* (default, no permission) or *Automatic Paste* (simulates <kbd>Cmd</kbd>+<kbd>V</kbd> into the previous app; needs Accessibility).
- **Saved History** — opt-in persistence for items you star. Kind-aware: text, URLs, files, images, and PDFs.
- **Privacy controls** — first-launch acknowledgement, app exclusions, pause/resume, and a one-click *Clear All Data*.
- **Zero third-party dependencies** — pure Swift + AppKit + SwiftData. No SPM dependencies.

---

## Requirements

- **macOS 15 (Sequoia)** or newer
- **Xcode Command Line Tools** (`xcode-select --install`)
- Swift 6.0 toolchain

---

## Install

### Option A — Build from source (quickest)

```bash
git clone https://github.com/ErnestHysa/clipboard-manager-all-in-one.git
cd clipboard-manager-all-in-one

# Build the .app bundle
./Scripts/build-app.sh

# Launch
open .build/ClipboardManagerAllInOne.app
```

The app appears in your menu bar. On first launch you'll get a short privacy notice — clipboard capture starts only after you acknowledge it.

### Option B — Pre-built release

When signed/DMG builds are published on the [Releases page](../../releases), download the `.dmg`, drag the app to `/Applications`, and open it. (Signed, notarized builds pass Gatekeeper without warnings. For unsigned builds from source, see [Contributing](CONTRIBUTING.md#running-an-unsigned-build).)

---

## Usage

1. **Copy anything** anywhere — text, a link, a file in Finder, a screenshot, an image from a browser, a PDF.
2. **Open the Quick Switcher** with <kbd>Cmd</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd>.
3. **Pick an item:**
   - **Click a row** (or arrow keys + <kbd>Return</kbd>) → performs the primary action for your paste mode.
   - **Click the star** (or <kbd>Cmd</kbd>+<kbd>S</kbd>) → saves/un-saves the item. The star never pastes — it's a separate control.
   - **Right-click a row** → context menu (Copy/Paste, Save/Remove, Delete from session).

### Quick Switcher controls

| Action | Shortcut |
|---|---|
| Open switcher | <kbd>Cmd</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd> (customizable) |
| Move selection | <kbd>↑</kbd> / <kbd>↓</kbd> |
| Primary action | <kbd>Return</kbd> |
| Toggle save | <kbd>Cmd</kbd>+<kbd>S</kbd> |
| Close | <kbd>Esc</kbd> |

### Paste modes

- **Copy Only** *(default)* — writes the selected item to the clipboard and shows a "Copied — press ⌘V to paste" confirmation. **No special permission needed.**
- **Automatic Paste** — hides the switcher, reactivates your previous app, and posts a synthetic <kbd>Cmd</kbd>+<kbd>V</kbd> for you. Requires **Accessibility** permission (granted in *System Settings → Privacy & Security → Accessibility*). Declining it does **not** break capture or copy-only mode.

### What gets captured

| Kind | Icon | Source | Notes |
|---|---|---|---|
| Plain text | `text.alignleft` | `.string` | Full text, deduplicated |
| URL | `link` | `.URL` type or http(s) text | Host as title, full URL as subtitle |
| File reference | `doc`/`folder` | Finder `.fileURL` copy | Paths only — **no file contents read** |
| Image | `photo` | TIFF/PNG/JPEG | Thumbnail preview, paste-back as image |
| Rich text | `doc.richtext` | `.rtf` | RTF + plain text fallback |
| HTML | `doc.richtext` | `.html` | HTML + plain text fallback |
| PDF | `doc.richtext` | `com.adobe.pdf` | Thumbnail of first page |

**Capture priority:** file references → image → PDF → URL → rich text → HTML → plain text. (When a browser copies an image, the pasteboard carries both image bytes *and* a source URL + text — image wins so you capture the image, not a throwaway path string.)

### Saved History

Saving is **explicit and opt-in**. Clipboard items are never auto-persisted.

- Star an item (or <kbd>Cmd</kbd>+<kbd>S</kbd>) to save it. Unstar to remove.
- Saved items survive quit/relaunch.
- Images/PDFs are stored as blob files **outside** the database; SwiftData holds only metadata.
- Storage dashboard in **Preferences → Saved History** shows counts, size, and warnings.
- Non-blocking warning at 1000 items; storage advisories at 250 MB (warning) and 1 GB (critical). Nothing is auto-deleted.

```
~/Library/Application Support/com.local.clipboard-manager-all-in-one/
├── SavedHistory.store      ← SwiftData metadata
└── Blobs/                  ← image/PDF blobs (metadata-only DB)
```

Saved history is not encrypted beyond normal macOS account/FileVault protection. *Clear Saved History* and *Clear All Data* delete records but do not guarantee forensic secure wipe.

---

## Privacy

This app has **no networking code**. Nothing leaves your machine.

- Clipboard contents captured only after you acknowledge the privacy notice.
- Current session is memory-only; quitting clears it completely.
- Excluded apps are skipped **before** clipboard contents are read.
- No OCR, no image analysis, no URL fetching, no page-title lookups.
- File references store paths only — never file contents.
- Automatic Paste's Accessibility grant is optional and used solely to post <kbd>Cmd</kbd>+<kbd>V</kbd>.

See [CONTRIBUTING.md](CONTRIBUTING.md) for the full privacy posture and how to audit it.

---

## Preferences

Open **Preferences…** from the menu bar. Five sections:

- **General** — Launch at Login, shortcuts to Saved History and the Privacy Notice.
- **Capture** — pause/resume, session limit, excluded apps, clear session.
- **Paste** — paste mode, live Accessibility status + troubleshooting command.
- **Saved History** — counts, size, warnings, open/clear/reveal.
- **Privacy** — summary + *Clear All Data*.

---

## Build & Development

```bash
# Run the full test suite (1000+ tests)
swift test

# Build the .app bundle (ad-hoc signed, local-only)
./Scripts/build-app.sh

# Install to a stable path for manual QA
./Scripts/install-local-qa.sh
open ~/Applications/ClipboardManagerAllInOne.app
```

For release packaging (Developer ID signing, notarization, DMG), see [Release/README.md](Release/README.md) and [CONTRIBUTING.md](CONTRIBUTING.md#release-packaging).

---

## Uninstall

```bash
# Quit the app first, then:
rm -rf ~/Applications/ClipboardManagerAllInOne.app
rm -rf ~/Library/Application\ Support/com.local.clipboard-manager-all-in-one
defaults delete com.local.clipboard-manager-all-in-one
tccutil reset Accessibility com.local.clipboard-manager-all-in-one   # optional
```

These are standard macOS removal operations; they don't guarantee secure deletion.

---

## Project Layout

```
Sources/ClipboardManagerAllInOne/   App source (Swift)
Tests/ClipboardManagerAllInOneTests/ XCTest suite
Resources/                           Info.plist, Entitlements.plist
Scripts/                             build / QA / release tooling
Release/                             release notes + manifest (artifacts gitignored)
Docs/                                design docs + internal project notebook
QA/                                  test plans, results, triage rules
ARCHITECTURE.md                      deep technical reference
TESTING.md                           test strategy & conventions
```

- [`ARCHITECTURE.md`](ARCHITECTURE.md) — full technical architecture (capture pipeline, storage, UI layers).
- [`Docs/PROJECT_NOTEBOOK.md`](Docs/PROJECT_NOTEBOOK.md) — chronological development notebook (phase history).
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — how to build, test, and contribute.

---

## Roadmap

Planned / in consideration:

- Additional image formats (HEIC, GIF, BMP)
- Full-screen image viewer
- OCR / text extraction from images
- EXIF metadata display
- Collections, tags, pinning
- iCloud sync (would remain opt-in)

**Not planned** (by design): analytics, telemetry, advertising, auto-update frameworks, networking of any kind.

---

## License

See the repository for license details. If no `LICENSE` file is present yet, all rights are reserved by the author pending license selection.

---

## Acknowledgements

Built with Apple's native frameworks: AppKit, SwiftData, Carbon (global hotkeys), PDFKit. No third-party libraries.
