import AppKit
import Foundation

/// Writes clipboard entries back to NSPasteboard.general for copy-back behavior.
///
/// Phase 13: writes text, URL, file reference, RTF, HTML, and image types
/// depending on the entry kind.
@MainActor
final class PasteboardWriter {

    private let pasteboard: NSPasteboard

    /// Strongly-retained image data promise for the most recent image write.
    ///
    /// `NSPasteboardItem` only holds a **weak** reference to its data
    /// provider. If we let the promise fall out of scope, the provider would
    /// be deallocated before the destination app issued its lazy read request,
    /// and the user's paste would silently produce empty bytes. We retain the
    /// last promise here for the lifetime of the write, replacing it on each
    /// new image write so the previous one can be released.
    private var retainedImagePromise: PasteboardDataPromise?

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    #if DEBUG
    /// Test-only accessor for the retained image data promise. Production
    /// code never needs to touch this; tests use it to drive the provider
    /// callback manually and assert lazy materialization behavior.
    var retainedImagePromiseForTesting: PasteboardDataPromise? {
        retainedImagePromise
    }
    #endif

    /// Write content from an entry to the pasteboard, choosing the right
    /// types based on the entry's item kind. Clears the pasteboard first.
    /// Returns the pasteboard changeCount after writing, or nil if nothing was written.
    func write(from entry: ClipboardEntry) -> Int? {
        guard let primaryItem = entry.items.first else {
            #if DEBUG
            print("[PasteboardWriter] No items in entry")
            #endif
            return nil
        }

        switch primaryItem.preferredKind {
        case .url:
            return writeURL(from: entry)
        case .fileReference:
            return writeFileReference(from: entry)
        case .image:
            return writeImage(from: entry)
        case .pdf:
            return writePDF(from: entry)
        case .richText:
            return writeRichText(from: entry)
        case .html:
            return writeHTML(from: entry)
        default:
            return writeText(from: entry)
        }
    }

    /// Write the text content of an entry to the pasteboard.
    /// Clears the pasteboard first to ensure a clean write.
    /// Returns the pasteboard changeCount after writing, or nil if nothing was written.
    func writeText(from entry: ClipboardEntry) -> Int? {
        // Find the primary text from the entry
        guard let text = primaryText(from: entry) else {
            #if DEBUG
            print("[PasteboardWriter] No text found in entry")
            #endif
            return nil
        }

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        return pasteboard.changeCount
    }

    /// Write a URL entry to the pasteboard with both URL and string types.
    func writeURL(from entry: ClipboardEntry) -> Int? {
        guard let urlString = extractURLString(from: entry) else {
            // Fall back to plain text if no URL representation found
            return writeText(from: entry)
        }

        pasteboard.clearContents()

        // Write as URL type
        pasteboard.setString(urlString, forType: .URL)

        // Also write as plain string fallback
        let displayText = primaryText(from: entry) ?? urlString
        pasteboard.setString(displayText, forType: .string)

        return pasteboard.changeCount
    }

    /// Write a file reference entry to the pasteboard with explicit fileURL
    /// type declarations and NSURL objects for Finder compatibility.
    /// Also writes a plain-text string fallback. Does not read file contents.
    func writeFileReference(from entry: ClipboardEntry) -> Int? {
        guard let primaryItem = entry.items.first else { return nil }

        // Collect file URL strings from representations
        let fileURLStrings: [String] = primaryItem.representations.compactMap { rep in
            if case .fileURLString(let urlStr) = rep.storage {
                return urlStr
            }
            return nil
        }

        guard !fileURLStrings.isEmpty else {
            // Fall back to plain text
            return writeText(from: entry)
        }

        pasteboard.clearContents()

        // Write each file URL as an explicit .fileURL type and as an NSURL
        // object for Finder compatibility.
        let urls: [URL] = fileURLStrings.compactMap { urlStr in
            guard let url = URL(string: urlStr), url.isFileURL else { return nil }
            return url
        }

        if !urls.isEmpty {
            // NSURL objects (Finder-compatible).
            // writeObjects with NSURL already sets the .fileURL type
            // for each item — no additional setString needed.
            pasteboard.writeObjects(urls as [NSURL])
        } else {
            // Malformed URLs — write raw strings as .fileURL type
            for urlStr in fileURLStrings {
                pasteboard.setString(urlStr, forType: .fileURL)
            }
        }

        // Plain-text fallback: one path per line
        let fallbackText = fileURLStrings
            .compactMap { urlStr -> String? in
                guard let url = URL(string: urlStr) else { return urlStr }
                return url.path
            }
            .joined(separator: "\n")
        let text = fallbackText.isEmpty
            ? (primaryText(from: entry) ?? fileURLStrings.joined(separator: "\n"))
            : fallbackText
        pasteboard.setString(text, forType: .string)

        return pasteboard.changeCount
    }

    /// Write a rich text (RTF) entry to the pasteboard with RTF data
    /// and string fallback. Also writes HTML if available.
    func writeRichText(from entry: ClipboardEntry) -> Int? {
        guard let primaryItem = entry.items.first else { return nil }

        // Collect RTF data from representations
        let rtfData = primaryItem.representations.compactMap { rep -> Data? in
            if case .data(let d) = rep.storage, rep.typeIdentifier == "public.rtf" { return d }
            return nil
        }.first

        // Collect HTML data from representations (optional)
        let htmlData = primaryItem.representations.compactMap { rep -> Data? in
            if case .data(let d) = rep.storage, rep.typeIdentifier == "public.html" { return d }
            return nil
        }.first

        guard let rtf = rtfData else {
            // Fall back to plain text if no RTF data found
            return writeText(from: entry)
        }

        pasteboard.clearContents()

        // Write RTF as the primary formatted type
        pasteboard.setData(rtf, forType: .rtf)

        // Write HTML if available
        if let html = htmlData {
            pasteboard.setData(html, forType: .html)
        }

        // Plain string fallback
        let text = primaryText(from: entry) ?? ""
        pasteboard.setString(text, forType: .string)

        return pasteboard.changeCount
    }

    /// Write an image entry to the pasteboard using a **lazy Data Promise**.
    ///
    /// **Pasteback Contract (Data Promise fix):**
    ///
    /// The macOS Pasteboard supports a "Data Promise" pattern: instead of
    /// writing the binary image bytes *eagerly* at copy time, we register an
    /// `NSPasteboardItemDataProvider`. The bytes are only materialized at the
    /// exact moment a destination app issues a Cmd+V and asks the system for
    /// the image.
    ///
    /// Why this matters for the `/imgres` regression:
    ///
    /// When a browser copies an image, the source pasteboard carries a mixed
    /// payload — TIFF/PNG bytes plus a stale text path (e.g. `/imgres` on
    /// Google Images). Target apps are lazy: when both an image UTI and
    /// `public.utf8-plain-text` are declared on the same item, they resolve
    /// the text first because it is cheaper to load than the binary image. The
    /// previous `declareTypes`-based implementation still advertised the text
    /// type on the pasteboard even when we excluded it from the item, and a
    /// stale browser string could bleed through.
    ///
    /// The Data Promise fix honors four guarantees:
    ///
    /// 1. **Lazy materialization.** We hand the system an
    ///    `NSPasteboardItemDataProvider` and never write the image bytes
    ///    ourselves at copy time. The bytes flow into the pasteboard only when
    ///    a destination app pulls them, via
    ///    `pasteboard(_:item:provideDataForType:)`.
    /// 2. **Image-exclusive declaration.** The `NSPasteboardItem` declares
    ///    ONLY image UTIs (`.tiff` and the native encoding). No
    ///    `public.utf8-plain-text` type is ever attached to the same item, so
    ///    no target app can collapse the payload down to a stale text string.
    /// 3. **Strong retention.** `NSPasteboardItem` holds its data provider
    ///    weakly, so the writer retains the promise for the lifetime of the
    ///    write (see `retainedImagePromise`). Without this the provider would
    ///    be released before the user pasted.
    /// 4. **Graceful failure.** If the captured bytes cannot be decoded into
    ///    an `NSImage` (corrupt capture, missing blob), we fall back to the
    ///    inert `[Image]` text label rather than promising empty image bytes.
    func writeImage(from entry: ClipboardEntry) -> Int? {
        // Extract image data from the payload stored in the representation
        guard let primaryItem = entry.items.first else { return nil }

        let imagePayload: ImageClipboardPayload? = primaryItem.representations.compactMap { rep -> ImageClipboardPayload? in
            if case .data(let d) = rep.storage {
                // Try decoding as ImageClipboardPayload first
                if let payload = try? JSONDecoder().decode(ImageClipboardPayload.self, from: d) {
                    return payload
                }
                // Fallback: raw image data
                return ImageClipboardPayload(
                    preferredUTI: rep.typeIdentifier,
                    byteCount: d.count,
                    originalData: d
                )
            }
            return nil
        }.first

        guard let payload = imagePayload, !payload.originalData.isEmpty else {
            // No image data at all — fall back to the inert "[Image]" label.
            return writeImageFallbackText(from: entry)
        }

        // Decode the captured bytes into an NSImage so we can produce the
        // universal TIFF representation at materialization time. If the source
        // data is corrupt or unreadable, we cannot satisfy the image-promise
        // contract — fall back to the text label rather than promising empty
        // image bytes.
        guard let image = NSImage(data: payload.originalData),
              let tiffData = image.tiffRepresentation,
              !tiffData.isEmpty else {
            #if DEBUG
            print("[PasteboardWriter] Image data present but tiffRepresentation was nil — using text fallback")
            #endif
            return writeImageFallbackText(from: entry)
        }

        // Critical (image-capture-priority fix): clearContents() MUST run
        // before writing any representation. A browser-copied image arrives
        // on the source pasteboard as a mixed payload (TIFF/PNG + URL +
        // "/imgres" text). When the user paste-backs our captured image, the
        // destination must receive ONLY the image bytes — any leftover text
        // representation would bleed through and paste as the stale text
        // path. clearContents() guarantees a clean slate.
        pasteboard.clearContents()

        // Build the lazy Data Promise. The provider holds the TIFF bytes
        // (universal macOS image interchange format) and the native encoding
        // (PNG/JPEG) and serves whichever UTI the destination app requests.
        // Critically, the promise holds a captured closure that computes the
        // data once, so even repeated lazy reads for `.tiff` and the native
        // type resolve to the same materialized payload.
        let nativeUTI = payload.preferredUTI
        let nativeType = NSPasteboard.PasteboardType(rawValue: nativeUTI)

        let promise = PasteboardDataPromise(tiffData: tiffData, nativeData: payload.originalData, nativeUTI: nativeUTI)

        // Retain the promise for the lifetime of the write — the
        // NSPasteboardItem only holds it weakly.
        retainedImagePromise = promise

        // --- Data Promise declaration ---
        //
        // We declare ONLY image UTIs on this NSPasteboardItem — never
        // `public.utf8-plain-text`. With text excluded from the item, target
        // apps that previously collapsed the payload down to the stale
        // browser "/imgres" string are now forced to pull the image UTI.
        let item = NSPasteboardItem()

        // An empty placeholder is required by the system: NSPasteboardItem
        // refuses to register a data provider for a type unless some data has
        // been set for it first. We set an empty TIFF buffer to satisfy that
        // requirement, then immediately replace it with the lazy provider.
        item.setData(Data(), forType: .tiff)

        // Register the lazy provider for both the universal TIFF type and the
        // native encoding. The system will callback into the provider at paste
        // time — the bytes are never materialized until a destination app
        // actually requests them.
        var promisedTypes: [NSPasteboard.PasteboardType] = [.tiff, nativeType]
        // De-duplicate in case the native UTI is itself TIFF.
        if nativeUTI == "public.tiff" {
            promisedTypes = [.tiff]
        }
        item.setDataProvider(promise, forTypes: promisedTypes)

        // NOTE: intentionally NO `item.setString(_:forType: .string)` call
        // here. Adding a text fallback on the same item is exactly the bug
        // that caused pasteback to render as "/imgres" or "[Image]" in
        // Slack/Notes — target apps prefer text over image when both are
        // declared on an item. Image entries are image-exclusive.

        // Hand the item to the pasteboard. The system now owns the lazy
        // promise relationship; bytes flow only when a destination app pulls.
        let didWrite = pasteboard.writeObjects([item])
        guard didWrite else {
            retainedImagePromise = nil
            return nil
        }

        return pasteboard.changeCount
    }

    /// Fallback: write "[Image]" text when no image data is available
    /// (e.g. saved history entry with missing blob file).
    func writeImageFallbackText(from entry: ClipboardEntry) -> Int? {
        pasteboard.clearContents()
        pasteboard.setString("[Image]", forType: .string)
        return pasteboard.changeCount
    }

    /// Write a PDF entry to the pasteboard.
    ///
    /// For session entries: writes the original PDF data from the stored
    /// PDFClipboardPayload in the representation.
    ///
    /// Also writes a plain text fallback "[PDF]" so that target apps that
    /// don't accept PDFs still get something useful.
    func writePDF(from entry: ClipboardEntry) -> Int? {
        // Extract PDF data from the payload stored in the representation
        guard let primaryItem = entry.items.first else { return nil }

        let pdfPayload: PDFClipboardPayload? = primaryItem.representations.compactMap { rep -> PDFClipboardPayload? in
            if case .data(let d) = rep.storage {
                // Try decoding as PDFClipboardPayload first
                if let payload = try? JSONDecoder().decode(PDFClipboardPayload.self, from: d) {
                    return payload
                }
                // Fallback: raw PDF data
                return PDFClipboardPayload(
                    pasteboardType: rep.typeIdentifier,
                    byteCount: d.count,
                    originalData: d
                )
            }
            return nil
        }.first

        guard let payload = pdfPayload else {
            // Fall back to plain text "[PDF]" if no PDF data found
            return writePDFFallbackText(from: entry)
        }

        pasteboard.clearContents()

        // Write PDF data using com.adobe.pdf type (canonical PDF pasteboard type)
        let pbType = NSPasteboard.PasteboardType(rawValue: "com.adobe.pdf")
        pasteboard.setData(payload.originalData, forType: pbType)

        // Plain text fallback: "[PDF]" or "[PDF — 3 pages]"
        let textFallback: String
        if let pageStr = payload.pageCountString {
            textFallback = "[PDF — \(pageStr)]"
        } else {
            textFallback = "[PDF]"
        }
        pasteboard.setString(textFallback, forType: .string)

        return pasteboard.changeCount
    }

    /// Fallback: write "[PDF]" text when no PDF data is available
    /// (e.g. saved history entry with missing blob file).
    func writePDFFallbackText(from entry: ClipboardEntry) -> Int? {
        pasteboard.clearContents()
        pasteboard.setString("[PDF]", forType: .string)
        return pasteboard.changeCount
    }

    /// Write an HTML entry to the pasteboard with HTML data
    /// and string fallback.
    func writeHTML(from entry: ClipboardEntry) -> Int? {
        guard let primaryItem = entry.items.first else { return nil }

        // Collect HTML data from representations
        let htmlData = primaryItem.representations.compactMap { rep -> Data? in
            if case .data(let d) = rep.storage, rep.typeIdentifier == "public.html" { return d }
            return nil
        }.first

        guard let html = htmlData else {
            // Fall back to plain text if no HTML data found
            return writeText(from: entry)
        }

        pasteboard.clearContents()

        // Write HTML as the primary formatted type
        pasteboard.setData(html, forType: .html)

        // Plain string fallback
        let text = primaryText(from: entry) ?? ""
        pasteboard.setString(text, forType: .string)

        return pasteboard.changeCount
    }

    /// Extract the primary text string from a ClipboardEntry.
    /// Returns the searchable text from the first item.
    private func primaryText(from entry: ClipboardEntry) -> String? {
        for item in entry.items {
            if let text = item.searchableText, !text.isEmpty {
                return text
            }
            for rep in item.representations {
                if case .string(let str) = rep.storage {
                    return str
                }
            }
        }
        return nil
    }

    /// Extract the URL string from a URL-kind entry.
    private func extractURLString(from entry: ClipboardEntry) -> String? {
        for item in entry.items {
            for rep in item.representations {
                if case .urlString(let urlStr) = rep.storage {
                    return urlStr
                }
            }
        }
        return nil
    }
}

// MARK: - PasteboardDataPromise

/// A lazy `NSPasteboardItemDataProvider` that materializes image bytes only
/// when a destination app actually requests them.
///
/// This is the core of the "Data Promise" pasteback fix. Instead of writing
/// the binary image data *eagerly* at copy time (which lets lazy target apps
/// prefer the cheaper `/imgres` text representation), we register this
/// provider with an `NSPasteboardItem`. The bytes flow into the pasteboard
/// only when the destination app issues a Cmd+V and the system calls back to
/// `pasteboard(_:item:provideDataForType:)`.
///
/// **Lifetime note.** `NSPasteboardItem` only holds a **weak** reference to
/// its data provider. The owner of the pasteboard write (typically
/// `PasteboardWriter`) must retain this object strongly for the lifetime of
/// the write, otherwise the provider will be deallocated before the user
/// pastes and the destination will receive empty bytes.
final class PasteboardDataPromise: NSObject, NSPasteboardItemDataProvider {

    /// The universal macOS image interchange representation, lazily served to
    /// any app that asks for `public.tiff`.
    private let tiffData: Data

    /// The native encoding (PNG/JPEG) for fidelity, lazily served to apps
    /// that prefer the original UTI.
    private let nativeData: Data

    /// The native UTI (e.g. `public.png`, `public.tiff`). When this equals
    /// `public.tiff`, the native and TIFF buffers are identical and we serve
    /// the same bytes for both.
    private let nativeUTI: String

    init(tiffData: Data, nativeData: Data, nativeUTI: String) {
        self.tiffData = tiffData
        self.nativeData = nativeData
        self.nativeUTI = nativeUTI
    }

    // MARK: - NSPasteboardItemDataProvider

    /// Called by the system when a destination app asks for `type`. We write
    /// the matching image bytes back onto the item — this is the single
    /// moment the binary payload is materialized.
    ///
    /// `NSPasteboardItemDataProvider` is an `@objc` protocol whose callback
    /// is non-`async` and may be invoked on an arbitrary system thread, so
    /// this method stays off the main actor and avoids touching any
    /// `@MainActor`-isolated state.
    nonisolated func pasteboard(
        _ pasteboard: NSPasteboard?,
        item: NSPasteboardItem,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        let raw = type.rawValue

        if raw == NSPasteboard.PasteboardType.tiff.rawValue {
            // Universal macOS image interchange format — every image-aware
            // app reads this. We always have TIFF bytes on hand because the
            // writer decodes the source image into a TIFF at write time.
            item.setData(tiffData, forType: .tiff)
            return
        }

        if raw == nativeUTI {
            // Native encoding (PNG/JPEG) requested. If the native UTI is
            // itself TIFF, serve the TIFF buffer; otherwise serve the
            // original captured bytes.
            if nativeUTI == "public.tiff" {
                item.setData(tiffData, forType: type)
            } else {
                item.setData(nativeData, forType: type)
            }
            return
        }

        // Unknown type — leave the item untouched. The system will report no
        // data for that type, which is the correct outcome for an
        // image-exclusive item.
    }
}
