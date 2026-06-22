import AppKit
import Foundation
import os

/// **Pasteboard Forensic Audit — Phase 1 instrumentation.**
///
/// A read-only "Spy" that dumps the *entire* contents of a pasteboard to the
/// console at the key moments of the pasteboard lifecycle. It is the
/// observational backbone of the "Secondary Overwrite" investigation: instead
/// of guessing whether our app sabotages the browser's image payload, we log
/// what the pasteboard actually contains **before** and **after** our capture
/// pipeline runs, and let the logs name the culprit.
///
/// # What it logs, per invocation
///
/// For **every** `NSPasteboardItem` on the pasteboard:
/// 1. The ordered list of declared types (UTI raw values).
/// 2. The UTI of the data currently sitting in each type, plus the byte count
///    of that data (0 bytes if the slot is empty / lazy-unfulfilled).
/// 3. A short, non-PII preview of any text payload (truncated).
///
/// Plus a pasteboard-level boolean that target apps effectively ask on Cmd+V:
/// `pasteboard.canReadObject(forClasses: [NSImage.self], options: nil)`.
///
/// # Read-only guarantee
///
/// This logger MUST never mutate the pasteboard. It only calls read APIs
/// (`pasteboardItems`, `types`, `data(forType:)`, `string(forType:)`,
/// `canReadObject`). This is the **Strict Capture Protocol** (Phase 3):
/// observation is passive. A write here would itself be the bug we are hunting.
///
/// # Where it is invoked
///
/// `ClipboardMonitor` calls it at two forensic moments:
/// - `preCapture`  — the instant a `changeCount` change is detected, BEFORE the
///   app reads/captures anything. This is "what the browser put there".
/// - `postCapture` — right after `readAndCapture()` finishes. This is "what
///   our app left there". If pre and post differ in a way we did not cause via
///   `PasteController`, the diff is the smoking gun.
enum PasteboardForensicLogger {

    /// The two lifecycle moments at which we snapshot the pasteboard.
    /// Used purely as a log label so a reader of the console can reconstruct
    /// the timeline of a copy event.
    enum Phase: String {
        case preCapture  = "PRE-CAPTURE  (browser/source payload)"
        case postCapture = "POST-CAPTURE (after our app processed it)"
    }

    /// A dedicated, buffered `os.Logger` so forensic output is structured,
    /// searchable (`log show --predicate 'subsystem == ...'`), and survives
    /// even when stdout is not attached (e.g. a LaunchAgent .app).
    private static let log = Logger(
        subsystem: "com.clipboard-manager.forensics",
        category: "PasteboardWatcher"
    )

    /// Dump the full pasteboard state to the console.
    ///
    /// - Parameters:
    ///   - phase: The lifecycle moment (used as a label).
    ///   - pasteboard: The pasteboard to inspect. Defaults to `.general`. Tests
    ///     inject an isolated named pasteboard.
    ///   - changeCount: The `changeCount` that triggered this snapshot, if any.
    ///     Logged so the reader can correlate the snapshot with the monitor's
    ///     `lastChangeCount` transitions.
    @MainActor
    static func snapshot(
        phase: Phase,
        pasteboard: NSPasteboard = .general,
        changeCount: Int? = nil
    ) {
        let lines = render(phase: phase, pasteboard: pasteboard, changeCount: changeCount)
        let block = lines.joined(separator: "\n")
        // Emit to BOTH os.Logger (persistent, structured) and print (visible in
        // the Xcode console / Terminal). The mandate requires enough os_log
        // statements to trace the execution flow during a copy event.
        log.notice("\n\(block, privacy: .public)")
        print(block)
    }

    /// Pure rendering — no side effects. Split out so tests can assert on the
    /// exact rendered output without touching `os.Logger` or stdout.
    @MainActor
    static func render(
        phase: Phase,
        pasteboard: NSPasteboard = .general,
        changeCount: Int? = nil
    ) -> [String] {
        let pbChangeCount = pasteboard.changeCount
        let items = pasteboard.pasteboardItems ?? []
        let canReadImage = pasteboard.canReadObject(forClasses: [NSImage.self], options: nil)

        var lines: [String] = []
        let header = """
        ┌──────────────────────────────────────────────────────────────────────
        │ 🕵️  PASTEBOARD FORENSIC SNAPSHOT — \(phase.rawValue)
        │      pasteboard.changeCount = \(pbChangeCount)\(changeCount.map { " (triggered by monitor count \($0))" } ?? "")
        │      itemCount = \(items.count)
        │      canReadObject([NSImage]) = \(canReadImage)
        └──────────────────────────────────────────────────────────────────────
        """
        lines.append(header)

        if items.isEmpty {
            lines.append("│ (no NSPasteboardItems — pasteboard is empty)")
        }

        for (itemIndex, item) in items.enumerated() {
            let types = item.types
            lines.append("│ ── ITEM \(itemIndex) — \(types.count) type(s) declared ──")
            for (typeIndex, type) in types.enumerated() {
                let uti = type.rawValue
                let dataBytes = item.data(forType: type)
                let byteCount = dataBytes?.count ?? 0
                let preview = previewString(for: type, data: dataBytes, item: item)
                lines.append("│   [\(typeIndex)] UTI=\(uti)  bytes=\(byteCount)\(preview.map { "  preview=\"\($0)\"" } ?? "")")
            }
        }

        let aggregate = (pasteboard.types ?? []).map(\.rawValue)
        lines.append("│ aggregate pasteboard.types (\(aggregate.count)): \(aggregate.isEmpty ? "(none)" : aggregate.joined(separator: ", "))")
        lines.append("└──────────────────────────────────────────────────────────────────────")
        return lines
    }

    /// Build a short, privacy-safe preview of a single type's payload.
    ///
    /// For text-like UTIs we show a truncated string. For image/PDF/binary UTIs
    /// we show a magic-byte hint so a reader can tell whether real image bytes
    /// are present (e.g. `magic=0x89504E47 PNG`) vs. an empty/lazy slot. We
    /// never dump the raw binary.
    @MainActor
    private static func previewString(
        for type: NSPasteboard.PasteboardType,
        data: Data?,
        item: NSPasteboardItem
    ) -> String? {
        let raw = type.rawValue
        let isTextType = (raw == "public.utf8-plain-text"
                          || raw == "public.text"
                          || raw == "NSStringPboardType"
                          || raw == "public.url")
        if isTextType {
            let text = item.string(forType: type) ?? ""
            if text.isEmpty { return "(empty)" }
            return truncate(text, to: 60)
        }
        guard let data, !data.isEmpty else { return "(empty)" }
        return magicHint(data)
    }

    /// Truncate a string for log preview, collapsing newlines so a multi-line
    /// payload stays on a single log line.
    private static func truncate(_ s: String, to max: Int) -> String {
        let collapsed = s.replacingOccurrences(of: "\n", with: "\\n")
                          .replacingOccurrences(of: "\r", with: "\\r")
        if collapsed.count <= max { return collapsed }
        return String(collapsed.prefix(max)) + "…"
    }

    /// Identify common image/PDF magic bytes so the forensic log can say, at a
    /// glance, whether the bytes sitting in an image UTI are actually image
    /// bytes or something else (e.g. the stale browser "/imgres" text that was
    /// mis-routed into the image slot).
    private static func magicHint(_ data: Data) -> String {
        guard data.count >= 4 else { return "magic=(<4 bytes)" }
        let p = data.prefix(8)
        let hex = "0x" + p.map { String(format: "%02X", $0) }.joined()
        let label: String
        if p.starts(with: [0x89, 0x50, 0x4E, 0x47]) { label = "PNG" }
        else if p.starts(with: [0xFF, 0xD8, 0xFF]) { label = "JPEG" }
        else if p.starts(with: [0x49, 0x49, 0x2A, 0x00]) || p.starts(with: [0x4D, 0x4D, 0x00, 0x2A]) { label = "TIFF" }
        else if p.starts(with: [0x25, 0x50, 0x44, 0x46]) { label = "PDF" }
        else if p.starts(with: [0x47, 0x49, 0x46, 0x38]) { label = "GIF" }
        else if data.count >= 2, p[0] == 0x42, p[1] == 0x4D { label = "BMP" }
        else { label = printableOrBinary(p) }
        return "magic=\(hex) \(label)"
    }

    /// If the leading bytes are printable ASCII, show them (useful for catching
    /// a stale text path like "/imgres" mis-sitting in an image UTI); otherwise
    /// label as binary.
    private static func printableOrBinary(_ p: Data) -> String {
        let prefix = p.prefix(8)
        let printable = prefix.filter { $0 >= 0x20 && $0 < 0x7F }
        if printable.count >= 3 {
            let s = String(data: Data(prefix), encoding: .ascii) ?? "binary"
            return "textish=\"\(truncate(s, to: 24))\""
        }
        return "binary"
    }
}
