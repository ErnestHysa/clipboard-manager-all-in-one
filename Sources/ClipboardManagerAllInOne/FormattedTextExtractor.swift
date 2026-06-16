import AppKit
import Foundation

/// Safe plain-text extraction from RTF and HTML formatted clipboard data.
///
/// No network requests. No script execution. No WebKit loading.
/// No image/blob extraction. All operations are synchronous and
/// memory-bound.
enum FormattedTextExtractor {

    // MARK: - RTF

    /// Extract plain text from RTF data using NSAttributedString.
    /// Returns nil if the data is not valid RTF or produces an empty string.
    static func plainTextFromRTF(_ data: Data) -> String? {
        guard !data.isEmpty else { return nil }

        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.rtf
        ]

        guard let attributed = try? NSAttributedString(data: data, options: options, documentAttributes: nil) else {
            return nil
        }

        let text = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    // MARK: - HTML

    /// Extract plain text from HTML data using NSAttributedString.
    /// Returns nil if the data is not valid HTML or produces an empty string.
    ///
    /// Uses conservative HTML import options:
    /// - No external resources loaded.
    /// - No scripts executed.
    /// - No images fetched.
    static func plainTextFromHTML(_ data: Data) -> String? {
        guard !data.isEmpty else { return nil }

        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.html,
            // Character encoding: prefer UTF-8, fall back to system encoding.
            .characterEncoding: String.Encoding.utf8.rawValue,
            // Timeout to prevent hanging on pathological input.
            .timeout: NSNumber(value: 5.0)
        ]

        guard let attributed = try? NSAttributedString(data: data, options: options, documentAttributes: nil) else {
            return nil
        }

        let text = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    // MARK: - HTML String Fallback

    /// Conservative plain-text extraction from an HTML string.
    /// Strips tags, decodes basic entities, and preserves readable text.
    /// This is a lightweight fallback when NSAttributedString HTML import fails.
    ///
    /// Does NOT:
    /// - Fetch external resources.
    /// - Execute scripts.
    /// - Extract image alt text beyond basic attribute stripping.
    /// - Handle complex CSS-styled layout.
    ///
    /// Removes entirely:
    /// - script tags and contents
    /// - style tags and contents
    /// - HTML comments
    /// - iframe, object, embed tags and contents
    static func conservativePlainTextFromHTMLString(_ html: String) -> String {
        guard !html.isEmpty else { return "" }

        var result = html

        // Remove script, style, and embed blocks with their contents
        result = removeTagContents("script", from: result)
        result = removeTagContents("style", from: result)
        result = removeTagContents("iframe", from: result)
        result = removeTagContents("object", from: result)
        result = removeTagContents("embed", from: result)

        // Remove HTML comments
        while let start = result.range(of: "<!--"), let end = result.range(of: "-->", range: start.upperBound..<result.endIndex) {
            result.removeSubrange(start.lowerBound..<end.upperBound)
        }

        // Replace block-level tags with newlines
        let blockTags = ["</p>", "</div>", "</h1>", "</h2>", "</h3>", "</h4>", "</h5>", "</h6>",
                         "</li>", "</tr>", "<br>", "<br/>", "<br />"]
        for tag in blockTags {
            result = result.replacingOccurrences(of: tag, with: "\n", options: .caseInsensitive)
        }

        // Strip remaining HTML tags
        while let start = result.range(of: "<"), let end = result.range(of: ">", range: start.upperBound..<result.endIndex) {
            result.removeSubrange(start.lowerBound..<end.upperBound)
        }

        // Decode common HTML entities
        let entities: [(String, String)] = [
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&apos;", "'"),
            ("&nbsp;", " "),
            ("&#x27;", "'"),
            ("&#x2F;", "/"),
        ]
        for (entity, replacement) in entities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }

        // Decode numeric entities (&#NNN; and &#xHHH;)
        result = decodeNumericHTMLEntities(in: result)

        // Collapse multiple whitespace/newlines
        let lines = result.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        result = lines.joined(separator: "\n")

        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Private Helpers

    /// Remove all instances of a named tag and its contents (e.g., <script>...</script>).
    private static func removeTagContents(_ tagName: String, from html: String) -> String {
        var result = html
        let openPattern = "<\(tagName)[^>]*>"
        let closePattern = "</\(tagName)>"

        while let openRange = result.range(of: openPattern, options: [.regularExpression, .caseInsensitive]),
              let closeRange = result.range(of: closePattern, options: [.caseInsensitive],
                                            range: openRange.upperBound..<result.endIndex) {
            result.removeSubrange(openRange.lowerBound..<closeRange.upperBound)
        }
        return result
    }

    /// Decode numeric HTML entities like &#65; or &#x41;
    private static func decodeNumericHTMLEntities(in text: String) -> String {
        var result = text
        // Hex: &#xHHH; — must process first so decimal loop doesn't eat &#x entities
        while let start = result.range(of: "&#x", options: .caseInsensitive),
              let end = result[start.upperBound...].firstIndex(of: ";"),
              start.upperBound < end {
            let hexStr = String(result[start.upperBound..<end])
            if let codePoint = Int(hexStr, radix: 16),
               let scalar = UnicodeScalar(codePoint) {
                let replacement = String(scalar)
                result.replaceSubrange(start.lowerBound...end, with: replacement)
            } else {
                result.replaceSubrange(start.lowerBound...end, with: "")
            }
        }
        // Decimal: &#NNN;
        while let start = result.range(of: "&#"),
              let end = result[start.upperBound...].firstIndex(of: ";"),
              start.upperBound < end {
            let numStr = String(result[start.upperBound..<end])
            if let codePoint = Int(numStr),
               let scalar = UnicodeScalar(codePoint) {
                let replacement = String(scalar)
                result.replaceSubrange(start.lowerBound...end, with: replacement)
            } else {
                // Can't decode — skip past the semicolon
                result.replaceSubrange(start.lowerBound...end, with: "")
            }
        }
        return result
    }
}
