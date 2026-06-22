import AppKit
import Foundation

/// Writes clipboard entries back to NSPasteboard.general for copy-back behavior.
///
/// Phase 13: writes text, URL, file reference, RTF, HTML, and image types
/// depending on the entry kind.
@MainActor
final class PasteboardWriter {

    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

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

    /// Write an image entry to the pasteboard.
    ///
    /// For session entries: writes the original image data from the stored
    /// ImageClipboardPayload in the representation.
    ///
    /// Also writes a plain text fallback "[Image]" so that target apps that
    /// don't accept images still get something useful.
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
            // Fall back to plain text "[Image]" if no image data found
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

        // Write the image using appropriate pasteboard type
        let imageUTI = payload.preferredUTI
        let pbType = NSPasteboard.PasteboardType(rawValue: imageUTI)
        pasteboard.setData(payload.originalData, forType: pbType)

        // Always write TIFF as a universal fallback (max compatibility).
        // NSImage can produce TIFF from any supported image format,
        // and TIFF is the universal image interchange format on macOS.
        if imageUTI != "public.tiff",
           let image = NSImage(data: payload.originalData),
           let tiffData = image.tiffRepresentation {
            pasteboard.setData(tiffData, forType: .tiff)
        }

        // Plain text fallback: "[Image]" or "[Image — 800×600]"
        let textFallback: String
        if let dimStr = payload.dimensionsString {
            textFallback = "[Image — \(dimStr)]"
        } else {
            textFallback = "[Image]"
        }
        pasteboard.setString(textFallback, forType: .string)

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
