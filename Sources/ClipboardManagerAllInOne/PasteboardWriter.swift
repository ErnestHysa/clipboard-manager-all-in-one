import AppKit
import Foundation

/// Writes clipboard entries back to NSPasteboard.general for copy-back behavior.
///
/// Phase 10: writes text, URL, file reference, RTF, and HTML types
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
