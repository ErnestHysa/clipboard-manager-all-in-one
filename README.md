# Clipboard Manager All In One

Native macOS clipboard history manager. Local-first, no third-party dependencies, no network access, no analytics.

## Current MVP Scope

This MVP implements a working "clipboard history picker":

1. Copy text → app captures it in memory
2. Press `Cmd+Shift+V` → Quick Switcher appears
3. Select an old item → it becomes the current clipboard
4. Press `Cmd+V` to paste manually

No Accessibility permission required for this MVP. Copy-back only — the app does not simulate keystrokes.

## Build & Run

```bash
# Build and create .app bundle
./Scripts/build-app.sh

# Run
open .build/ClipboardManagerAllInOne.app
```

Or build without bundling:
```bash
swift build
.build/debug/ClipboardManagerAllInOne
```

## Completed Phases

- [x] Phase 0: Project skeleton
- [x] Phase 1: Menu bar app
- [x] Phase 2: Text clipboard monitor
- [x] Phase 3: In-memory session history
- [x] Phase 4: Quick Switcher + global shortcut
- [x] Phase 4.5: Copy-back selection behavior

## Intentionally Not Implemented (Deferred)

- Direct auto-paste with CGEvent / Accessibility
- Saved history / SwiftData persistence
- Favorites, pins, collections
- Image / PDF / blob storage
- Multi-paste mode
- Shortcut recorder UI
- Full preferences window
- Onboarding window
- App exclusions
- Launch at login
- Notarization / DMG
- Notifications
- Metal rendering

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full design document.

## Privacy

- Your clipboard history stays on your Mac.
- Nothing is sent to a server. No analytics, telemetry, cloud sync, or advertising code.
- Current-session text and metadata are kept in memory only in this MVP.
- macOS may gate pasteboard content access on macOS 15.4+.

## Requirements

- macOS 15 Sequoia or later
- Swift 6 / Xcode 16 toolchain
