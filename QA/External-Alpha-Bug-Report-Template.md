# External Alpha Bug Report Template

**App:** Clipboard Manager All In One (Alpha 0.4.0)

Please copy the template below and fill in as much as you can. Send bug reports to the developer or fill them into the designated feedback channel.

---

## Bug Report

```
### Environment

**macOS version:**  (e.g. 15.4)
**Mac model:**  (e.g. MacBook Pro 16" M3 Pro)
**Apple Silicon / Intel:**  (Apple Silicon / Intel)
**App version/build:**  (check menu bar → About or see Preferences → Storage → Copy Diagnostic Report)
**Installed path:**  (e.g. /Applications/ClipboardManagerAllInOne.app or ~/Applications/ClipboardManagerAllInOne.app)
**Signed/Ad-hoc/Notarized:**  (Ad-hoc unless told otherwise)
**Accessibility granted:**  (yes / no — check System Settings → Privacy & Security → Accessibility)
**Launch at Login enabled:**  (yes / no)
**Paste mode:**  (Copy Only / Automatic Paste)
**Custom shortcut:**  (yes / no — if yes, what shortcut)

### Steps to Reproduce

1. 
2. 
3. 

### Expected Result

### Actual Result

### Does It Happen Every Time?

(yes / no / sometimes — describe pattern)

### Copied Content Type

(text / URL / file reference / rich text / HTML / image / PDF — do NOT paste the actual content)

### Diagnostic Reports (if applicable)

**For storage issues:** Open Preferences → Storage → Copy Diagnostic Report, then paste below.

**For capture issues:** The developer may ask for pasteboard diagnostics. If you're comfortable with Terminal, the developer will provide instructions.

### Screenshot / Screen Recording (if comfortable)

(A screenshot or screen recording can help, but is optional. Do NOT include screenshots that show private clipboard content.)
```

---

## Privacy Guidelines for Bug Reports

### What NOT to Include

- **DO NOT paste raw clipboard contents** — never include actual copied text, URLs, passwords, personal notes, filenames, file paths, or any other private content.
- **DO NOT include screenshots that show private clipboard content** — blur or crop out any sensitive information.
- **DO NOT include image/PDF data** from your clipboard — describe the kind of content generically (e.g. "screenshot of a web page", "PDF from Preview").
- **Diagnostic reports are safe to share** — they contain storage counts, sizes, and metadata but do NOT include raw clipboard text, image data, or PDF data.

### What IS Safe to Include

- macOS version and Mac model
- App version and build number
- Steps to reproduce described generically
- Generic description of the content type (e.g. "plain text", "URL from Safari", "image from Preview")
- Whether it happens every time or intermittently
- Diagnostic reports from Preferences → Storage (these are designed to be privacy-safe)
- Screenshots of app UI (Preferences, Quick Switcher, Saved History) — just avoid including actual clipboard content

### How to Describe Copied Content Without Sharing Private Content

Instead of:
> "I copied 'mysecretpassword123' from Notes and..."

Say:
> "I copied plain text from Notes and..."

Instead of:
> "I copied https://mybank.com/account/12345 from Safari and..."

Say:
> "I copied a URL from Safari and..."

Instead of:
> "I copied a screenshot showing my tax return from Preview and..."

Say:
> "I copied an image from Preview and..."
