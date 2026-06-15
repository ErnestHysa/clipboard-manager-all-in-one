import AppKit
import Foundation

/// Writes clipboard entries back to NSPasteboard.general for copy-back behavior.
///
/// MVP: text only. Writes the searchable text from the entry's first text item.
@MainActor
final class PasteboardWriter {

    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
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

    /// Extract the primary text string from a ClipboardEntry.
    /// Returns the searchable text from the first item with a string representation.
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
}
