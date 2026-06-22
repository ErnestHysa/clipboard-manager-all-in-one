import Foundation

/// The capture decision after examining available pasteboard content.
enum ClipboardCaptureCandidate: Equatable {
    /// File reference(s) — explicit file URLs present on pasteboard.
    case fileReference([String])
    /// URL — pasteboard URL type or plain text detected as URL.
    case url(String)
    /// Rich text (RTF) with extracted plain text. Optionally also has HTML data.
    case richText(rtfData: Data, plainText: String, htmlData: Data?)
    /// HTML with extracted plain text.
    case html(htmlData: Data, plainText: String)
    /// Image data with known UTI.
    case image(data: Data, uti: String)
    /// PDF data from the pasteboard.
    case pdf(data: Data)
    /// Plain text — any text that is not a URL.
    case plainText(String)
    /// Nothing usable on the pasteboard.
    case none
}

/// Pure, testable component that chooses which capture candidate to prefer
/// from already-read pasteboard content.
///
/// Priority (highest to lowest):
/// 1. File reference — when explicit file URL types are present.
///    Finder copies of files can include URL-like strings; file references
///    outrank URL detection to avoid misclassifying Finder copies as URLs.
/// 2. Image — when known image data exists and is within the session cap.
/// 3. PDF — when known PDF data exists and is within the session cap.
/// 4. URL — pasteboard URL type (explicit URL type).
/// 5. Rich text / RTF — when RTF data is present and plain text can be extracted.
/// 6. HTML — when HTML data is present and plain text can be extracted.
/// 7. Plain text that validates as URL — plain text detected as http(s) URL.
/// 8. Plain text — any readable text.
/// 9. None — no supported content.
///
/// Phase 14 note: PDF is placed after image but before formatted text so
/// that image bytes outrank PDF bytes, but PDF bytes outrank RTF/HTML text
/// representations. Finder PDF copies remain file references.
///
/// Browser capture note (image-capture-priority fix): Image is ranked
/// **above** URL, RTF, HTML, and plain text. Modern browsers (Safari/Chrome)
/// place a *mixed payload* on the pasteboard when an image is copied: the
/// image bytes (TIFF/PNG) arrive alongside `public.url` (the source page
/// URL), `public.html`, and `public.utf8-plain-text` (often a stripped path
/// like "/imgres"). Ranking image above these types guarantees the actual
/// image data is captured rather than the throwaway text representation.
/// File references remain the sole override — an explicit Finder copy of a
/// non-image file still resolves to a file reference.
///
/// This is intentionally a pure function with no AppKit or NSPasteboard
/// dependencies, so it can be unit-tested exhaustively.
enum ClipboardCapturePlanner {

    /// Maximum size for RTF/HTML formatted data before falling back to plain text.
    /// 1 MB cap prevents memory pressure from unusually large pasteboard data.
    static let maxFormattedDataSize: Int = 1_048_576

    /// Choose the highest-priority capture candidate from available content.
    ///
    /// - Parameters:
    ///   - fileURLs: File URL strings read from the pasteboard (nil = none available).
    ///   - url: URL string read from the pasteboard URL type (nil = none).
    ///   - imageData: Image data read from the pasteboard (nil = none).
    ///   - imageUTI: UTI of the image data (nil if no image).
    ///   - pdfData: PDF data read from the pasteboard (nil = none).
    ///   - rtfData: RTF data read from the pasteboard (nil = none).
    ///   - htmlData: HTML data read from the pasteboard (nil = none).
    ///   - plainText: Plain text string read from the pasteboard (nil = none).
    ///   - urlDetector: Closure that detects whether a plain text string is a URL.
    ///     Defaults to `PasteboardReader.detectURL(in:)`.
    /// - Returns: The highest-priority candidate, or `.none` if nothing is available.
    static func chooseCandidate(
        fileURLs: [String]?,
        url: String?,
        imageData: Data? = nil,
        imageUTI: String? = nil,
        pdfData: Data? = nil,
        rtfData: Data? = nil,
        htmlData: Data? = nil,
        plainText: String?,
        urlDetector: (String) -> String? = PasteboardReader.detectURL(in:)
    ) -> ClipboardCaptureCandidate {
        // Priority 1: file reference if file URLs exist
        if let fileURLs, !fileURLs.isEmpty {
            return .fileReference(fileURLs)
        }

        // Priority 2: image if within session cap.
        // Image must outrank URL/HTML/plain text: when a browser copies an
        // image, the pasteboard carries BOTH the image bytes AND a URL/text
        // representation (e.g. the source page URL or a stripped path like
        // "/imgres"). Capturing the image here prevents the throwaway text
        // from winning. (image-capture-priority fix)
        if let imgData = imageData, let uti = imageUTI, !imgData.isEmpty,
           imgData.count <= ImageCaptureLimits.maxSessionImageBytes {
            return .image(data: imgData, uti: uti)
        }

        // Priority 3: PDF if within session cap
        if let pdf = pdfData, !pdf.isEmpty,
           pdf.count <= PDFCaptureLimits.maxSessionPDFBytes {
            return .pdf(data: pdf)
        }

        // Priority 4: pasteboard URL type
        if let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .url(url)
        }

        // Extract plain text for RTF/HTML processing
        let extracted = plainText.flatMap { t in
            t.trimmingCharacters(in: .whitespacesAndNewlines)
        }.flatMap { t in t.isEmpty ? nil : t }

        // Priority 5: Rich text / RTF
        if let rtf = rtfData, !rtf.isEmpty, rtf.count <= maxFormattedDataSize {
            // Try to extract plain text from RTF — must succeed on its own;
            // invalid RTF data falls through to HTML/plain text.
            if let rtfPlain = FormattedTextExtractor.plainTextFromRTF(rtf) {
                // Check if the RTF plain text is just a URL with no meaningful
                // formatting — if so, classify as URL instead (Phase 10A).
                if let detectedURL = urlDetector(rtfPlain),
                   htmlData == nil || (htmlData.map({ isMinimalHTMLWrapper($0, for: detectedURL) }) ?? true) {
                    return .url(detectedURL)
                }
                let html = htmlData.flatMap { d in
                    (d.isEmpty || d.count > maxFormattedDataSize) ? nil : d
                }
                return .richText(rtfData: rtf, plainText: rtfPlain, htmlData: html)
            }
        }

        // Priority 6: HTML
        if let html = htmlData, !html.isEmpty, html.count <= maxFormattedDataSize {
            // Try to extract plain text from HTML
            let htmlPlain = FormattedTextExtractor.plainTextFromHTML(html) ?? extracted
            if let text = htmlPlain {
                // Phase 10A heuristic: if HTML plain text is exactly one valid URL
                // and the HTML wrapper is minimal (browser address bar copy),
                // classify as URL instead of HTML.
                if let detectedURL = urlDetector(text),
                   isMinimalHTMLWrapper(html, for: detectedURL) {
                    return .url(detectedURL)
                }
                return .html(htmlData: html, plainText: text)
            }
        }

        // Priority 7 & 8: plain text — detect if it's a URL, otherwise plain text
        if let text = extracted {
            if let detectedURL = urlDetector(text) {
                return .url(detectedURL)
            }
            return .plainText(text)
        }

        return .none
    }

    // MARK: - Private Helpers

    /// Check whether HTML data is a minimal wrapper around a URL string.
    ///
    /// Detects browser address bar copies where the HTML is just a simple
    /// container with no meaningful formatting. This prevents a copied URL
    /// from being misclassified as HTML.
    ///
    /// Heuristic: strip all HTML tags and entity-decode the result. If the
    /// resulting text is equal to the URL (ignoring whitespace), treat it
    /// as a minimal wrapper.
    private static func isMinimalHTMLWrapper(_ htmlData: Data, for urlString: String) -> Bool {
        guard let htmlStr = String(data: htmlData, encoding: .utf8) else {
            return false
        }
        let stripped = FormattedTextExtractor.conservativePlainTextFromHTMLString(htmlStr)
        return stripped == urlString
    }
}
