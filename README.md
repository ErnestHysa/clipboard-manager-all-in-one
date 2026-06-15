# Clipboard Manager All In One

Native macOS clipboard history manager. Local-first, no third-party dependencies, no network access, no analytics.

## What This App Does

A working "clipboard history picker" with two paste modes:

1. Copy text anywhere on your Mac — the app captures it in memory
2. Press `Cmd+Shift+V` — the Quick Switcher appears near your cursor
3. Click an item (or arrow + Return) — it becomes the current clipboard
4. Depending on your paste mode:
   - **Copy Only** (default): a brief "Copied — press Cmd+V to paste" confirmation appears
   - **Automatic Paste**: the app hides the switcher, reactivates your previous app, and simulates Cmd+V for you

Copy-only mode needs no special permission. Automatic Paste requires Accessibility because the app sends a synthetic Cmd+V into the previous app.

## Build & Run

```bash
# Run unit tests
swift test

# Build and create .app bundle
./Scripts/build-app.sh

# Launch
open .build/ClipboardManagerAllInOne.app
```

Or build without bundling:
```bash
swift build
.build/debug/ClipboardManagerAllInOne
```

## Implemented Scope (Phase 5)

- Text-only clipboard capture via `NSPasteboard.general.changeCount` polling
- In-memory session history (max 100 items, oldest evicted on overflow)
- Menu bar app (`LSUIElement = true`, no Dock icon)
- Quick Switcher panel (420x480, positioned near cursor, clamped to screen bounds)
- Single-click or Return to copy an item back to the clipboard
- Copy-back confirmation ("Copied — press Cmd+V to paste")
- Self-write suppression via changeCount targeting + time-window fallback
- Deduplication (same text copied twice is not added twice)
- Pause/resume capture
- Clear current session
- Global shortcut `Cmd+Shift+V` via Carbon `RegisterEventHotKey`
- Shortcut failure visibility ("Shortcut unavailable" in the menu if registration fails)
- Privacy-aware pasteboard access controller (graceful nil handling, no crashes)
- **Paste mode toggle** (Copy Only / Automatic Paste) in the menu bar
- **Accessibility-gated direct paste-back** via CGEvent Cmd+V simulation
- **Previous app tracking** via `NSWorkspace.frontmostApplication` PID matching
- **Graceful fallback** to copy-only when AX is missing, previous app is nil, or activation fails

## Not Implemented Yet (Deferred)

These are intentionally excluded and planned for later phases:

- Saved history (disk persistence via SwiftData)
- Image / PDF / blob capture
- Rich text / HTML / URL capture
- Preferences window
- App exclusions
- Launch at login
- Onboarding window
- Notifications
- Notarization / DMG distribution
- Metal rendering

## Automatic Paste / Accessibility

**Copy-only mode** needs no Accessibility permission. The app writes to `NSPasteboard.general` and you paste manually with Cmd+V.

**Automatic Paste** needs Accessibility because the app sends a synthetic Cmd+V key event (CGEvent) into the previously active application. Without Accessibility trust, CGEvent.post does nothing and the paste fails silently.

The app asks for Accessibility permission only when you enable Automatic Paste from the menu or first attempt to use it. It never requests Accessibility at launch.

If permission is declined or not yet granted:
- No CGEvent is posted.
- The selected item is still copied to the clipboard.
- You can paste manually with Cmd+V.
- A "Enable Automatic Paste..." item appears in the menu bar, linking to System Settings.

Some apps may refuse synthetic paste events (e.g. certain sandboxed apps or security-focused input fields). In those cases, press Cmd+V manually after the item is copied.

## Troubleshooting

**Cmd+Shift+V does not open the picker:**
Another app may already own that shortcut. Open the menu bar item and check for "Shortcut unavailable". You can still open the picker from "Open Clipboard History" in the menu.

**No items appear after copying:**
Make sure capture is not paused (check the menu for "Resume Capture"). The monitor polls every 0.5 seconds, so allow a brief moment after copying.

## Pasteboard Privacy Note

macOS may display a transient banner ("Clipboard Manager pasted from AppName") when the app reads clipboard contents. This is expected behavior on macOS 15.4+.

The app distinguishes between:
- **changeCount polling** — a lightweight integer check that does NOT read clipboard content and does not trigger privacy indicators.
- **Content reads** — reading the actual string from the pasteboard, which may trigger the system banner on macOS 15.4+.

If a pasteboard read fails or returns nil (empty clipboard, non-text content, concealed content from password managers), the app logs a non-fatal message and continues without crashing.

## Completed Phases

- [x] Phase 0: Project skeleton
- [x] Phase 1: Menu bar app
- [x] Phase 2: Text clipboard monitor
- [x] Phase 3: In-memory session history
- [x] Phase 4: Quick Switcher + global shortcut
- [x] Phase 4.5: Copy-back selection behavior
- [x] Phase 4.6: MVP validation and hardening
- [x] Phase 5: Accessibility-gated direct paste-back

## Privacy

- Your clipboard history stays on your Mac.
- Nothing is sent to a server. No analytics, telemetry, cloud sync, or advertising code.
- Current-session text and metadata are kept in memory only.
- macOS may gate pasteboard content access on macOS 15.4+.

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full design document.
See [TESTING.md](TESTING.md) for the manual QA checklist.

## Requirements

- macOS 15 Sequoia or later
- Swift 6 / Xcode 16 toolchain
