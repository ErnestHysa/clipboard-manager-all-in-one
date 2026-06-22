import AppKit
import Foundation

/// A lightweight snapshot of pasteboard state for debugging and QA.
///
/// Does NOT read file contents, does NOT fetch URLs, and does NOT
/// capture unknown raw data. Safe to call from tests or debug UIs.
struct PasteboardDiagnosticSnapshot {
    /// The pasteboard changeCount at snapshot time.
    let changeCount: Int
    /// Number of pasteboard items.
    let itemCount: Int
    /// Array of type identifier arrays — one per pasteboard item.
    /// Each inner array contains the string raw values of the types
    /// available for that item.
    let itemTypes: [[String]]
    /// Whether a plain string type is available on any item.
    let hasString: Bool
    /// Whether a URL type (.URL) is available on any item.
    let hasURL: Bool
    /// Whether a file URL type (.fileURL) is available on any item.
    let hasFileURL: Bool
    /// Whether RTF data is available on any item.
    let hasRTF: Bool
    /// Whether HTML data is available on any item.
    let hasHTML: Bool
    /// Whether known image data (TIFF/PNG/JPEG) is available on any item.
    /// Phase 13A: added for image QA diagnostics.
    let hasImage: Bool
    /// Whether known PDF data is available on any item.
    /// Phase 14: added for PDF diagnostics.
    let hasPDF: Bool
    /// Array of PDF UTI strings available across all items.
    /// Phase 14A: added for PDF QA diagnostics.
    let pdfTypes: [String]
    /// Byte count of each PDF type on the first item, keyed by UTI.
    /// Phase 14A: added for PDF QA diagnostics.
    let pdfByteCountByType: [String: Int]
    /// The chosen PDF type that would be read (first priority: com.adobe.pdf > public.pdf).
    /// Phase 14A: added for PDF QA diagnostics.
    let chosenPDFType: String?
    /// Whether the chosen PDF is within the session size cap.
    /// Phase 14A: added for PDF QA diagnostics.
    let pdfWithinSessionCap: Bool
    /// The first PDF type in priority order from the pasteboard type list.
    /// Phase 14A: shows which PDF type appears first (highest fidelity).
    let firstPDFTypeOrder: [String]
    /// Array of image UTI strings available across all items.
    /// Phase 13A: added for image QA diagnostics.
    let imageTypes: [String]
    /// Byte count of each image type on the first item, keyed by UTI.
    /// Phase 13A: added for image QA diagnostics.
    let imageByteCountByType: [String: Int]
    /// The chosen image type that would be read (first priority: TIFF > PNG > JPEG).
    /// Phase 13A: added for image QA diagnostics.
    let chosenImageType: String?
    /// Whether the chosen image is within the session size cap.
    /// Phase 13A: added for image QA diagnostics.
    let imageWithinSessionCap: Bool
    /// Byte count of RTF data on the first item, if available.
    let rtfByteCount: Int?
    /// Byte count of HTML data on the first item, if available.
    let htmlByteCount: Int?
    /// Byte count of plain string on the first item, if available.
    let plainStringByteCount: Int?
    /// The type order of the first pasteboard item (the order in which
    /// NSPasteboard reports types — highest-fidelity first).
    let firstItemTypeOrder: [String]
    /// The first image type in priority order from the pasteboard type list.
    /// Phase 13A: shows which image type appears first (highest fidelity).
    let firstItemImageTypeOrder: [String]
    /// A short preview of the plain text content, if available.
    /// Truncated to avoid reading large amounts of text.
    let stringPreview: String?
    /// The capture candidate that would be chosen from this snapshot.
    /// Computed from the available types and content.
    let captureCandidate: String?

    /// Format the snapshot as a human-readable multi-line string
    /// suitable for logging, debugging, or copying to clipboard.
    func formatted() -> String {
        var lines: [String] = []
        lines.append("changeCount: \(changeCount)")
        lines.append("itemCount: \(itemCount)")
        lines.append("hasString: \(hasString)")
        lines.append("hasURL: \(hasURL)")
        lines.append("hasFileURL: \(hasFileURL)")
        lines.append("hasRTF: \(hasRTF)")
        lines.append("hasHTML: \(hasHTML)")
        lines.append("hasImage: \(hasImage)")
        lines.append("hasPDF: \(hasPDF)")
        if !pdfTypes.isEmpty {
            lines.append("pdfTypes: \(pdfTypes.joined(separator: ", "))")
        }
        if !pdfByteCountByType.isEmpty {
            lines.append("pdfByteCountByType:")
            for (uti, count) in pdfByteCountByType.sorted(by: { $0.key < $1.key }) {
                lines.append("  \(uti): \(PDFCaptureLimits.formatBytes(count))")
            }
        }
        if let chosen = chosenPDFType {
            lines.append("chosenPDFType: \(chosen)")
        }
        lines.append("pdfWithinSessionCap: \(pdfWithinSessionCap)")
        if !firstPDFTypeOrder.isEmpty {
            lines.append("firstPDFTypeOrder: \(firstPDFTypeOrder.joined(separator: ", "))")
        }
        if !imageTypes.isEmpty {
            lines.append("imageTypes: \(imageTypes.joined(separator: ", "))")
        }
        if !imageByteCountByType.isEmpty {
            lines.append("imageByteCountByType:")
            for (uti, count) in imageByteCountByType.sorted(by: { $0.key < $1.key }) {
                lines.append("  \(uti): \(ImageCaptureLimits.formatBytes(count))")
            }
        }
        if let chosen = chosenImageType {
            lines.append("chosenImageType: \(chosen)")
        }
        lines.append("imageWithinSessionCap: \(imageWithinSessionCap)")
        if let rtf = rtfByteCount {
            lines.append("rtfByteCount: \(rtf)")
        }
        if let html = htmlByteCount {
            lines.append("htmlByteCount: \(html)")
        }
        if let plain = plainStringByteCount {
            lines.append("plainStringByteCount: \(plain)")
        }
        if !firstItemTypeOrder.isEmpty {
            lines.append("firstItemTypeOrder: \(firstItemTypeOrder.joined(separator: ", "))")
        }
        if !firstItemImageTypeOrder.isEmpty {
            lines.append("firstItemImageTypeOrder: \(firstItemImageTypeOrder.joined(separator: ", "))")
        }
        if let candidate = captureCandidate {
            lines.append("captureCandidate: \(candidate)")
        }
        lines.append("itemTypes:")
        for (i, types) in itemTypes.enumerated() {
            lines.append("  item \(i): \(types.joined(separator: ", "))")
        }
        if let preview = stringPreview {
            lines.append("stringPreview: \(preview)")
        } else {
            lines.append("stringPreview: nil")
        }
        return lines.joined(separator: "\n")
    }
}

/// Developer-only pasteboard diagnostic utility.
///
/// Inspects pasteboard types and provides a snapshot of the current state
/// without reading file contents, fetching URLs, or capturing unknown data.
///
/// Usage (debug builds only):
/// ```
/// let snap = PasteboardDiagnostics.snapshot()
/// print(snap.formatted())
/// ```
enum PasteboardDiagnostics {

    /// Take a read-only snapshot of the general pasteboard.
    ///
    /// This reads pasteboard types and a short plain-text preview but
    /// does NOT read file contents, fetch URLs, or capture raw unknown data.
    ///
    /// Phase 10A: includes RTF/HTML flags, byte counts, type order,
    /// and a capture candidate label for formatted-text QA.
    @MainActor
    static func snapshot() -> PasteboardDiagnosticSnapshot {
        let pb = NSPasteboard.general
        let items = pb.pasteboardItems ?? []

        let itemTypes: [[String]] = items.map { item in
            item.types.map { $0.rawValue }
        }

        let allTypes = itemTypes.flatMap { $0 }
        let hasString = allTypes.contains(NSPasteboard.PasteboardType.string.rawValue)
            || allTypes.contains("public.utf8-plain-text")
        let hasURL = allTypes.contains(NSPasteboard.PasteboardType.URL.rawValue)
        let hasFileURL = allTypes.contains(NSPasteboard.PasteboardType.fileURL.rawValue)
            || allTypes.contains("public.file-url")
        let hasRTF = allTypes.contains(NSPasteboard.PasteboardType.rtf.rawValue)
            || allTypes.contains("public.rtf")
        let hasHTML = allTypes.contains(NSPasteboard.PasteboardType.html.rawValue)
            || allTypes.contains("public.html")

        // Phase 13A: image detection
        let knownImageUTIs = ["public.tiff", "public.png", "public.jpeg", "public.jpg"]
        let hasImage = allTypes.contains(where: { knownImageUTIs.contains($0) })
        let imageTypes: [String] = allTypes.filter { knownImageUTIs.contains($0) }

        // Phase 14: PDF detection
        let knownPDFUTIs = ["com.adobe.pdf", "public.pdf"]
        let hasPDF = allTypes.contains(where: { knownPDFUTIs.contains($0) })
        let pdfTypes: [String] = allTypes.filter { knownPDFUTIs.contains($0) }

        // First item type order (preserves NSPasteboard fidelity ordering)
        let firstItemTypeOrder: [String] = items.first?.types.map { $0.rawValue } ?? []
        // Image types in first-item priority order
        let firstItemImageTypeOrder: [String] = firstItemTypeOrder.filter { knownImageUTIs.contains($0) }

        // Byte counts from first item only (avoid reading all items)
        let firstItem = items.first

        // Phase 13A: image byte counts and chosen type
        let imageByteCountByType: [String: Int] = {
            guard hasImage, let item = firstItem else { return [:] }
            var dict: [String: Int] = [:]
            for uti in imageTypes {
                let pbType = NSPasteboard.PasteboardType(rawValue: uti)
                if let data = item.data(forType: pbType), !data.isEmpty {
                    dict[uti] = data.count
                }
            }
            return dict
        }()

        let chosenImageType: String? = {
            guard hasImage else { return nil }
            // Priority order: TIFF > PNG > JPEG
            for uti in ["public.tiff", "public.png", "public.jpeg", "public.jpg"] {
                if imageTypes.contains(uti) { return uti }
            }
            return nil
        }()

        let imageWithinSessionCap: Bool = {
            guard let chosen = chosenImageType,
                  let byteCount = imageByteCountByType[chosen] else { return false }
            return byteCount <= ImageCaptureLimits.maxSessionImageBytes
        }()

        // Phase 14A: PDF byte counts and chosen type
        let pdfByteCountByType: [String: Int] = {
            guard hasPDF, let item = firstItem else { return [:] }
            var dict: [String: Int] = [:]
            for uti in pdfTypes {
                let pbType = NSPasteboard.PasteboardType(rawValue: uti)
                if let data = item.data(forType: pbType), !data.isEmpty {
                    dict[uti] = data.count
                }
            }
            return dict
        }()

        let chosenPDFType: String? = {
            guard hasPDF else { return nil }
            // Priority order: com.adobe.pdf > public.pdf
            for uti in ["com.adobe.pdf", "public.pdf"] {
                if pdfTypes.contains(uti) { return uti }
            }
            return nil
        }()

        let pdfWithinSessionCap: Bool = {
            guard let chosen = chosenPDFType,
                  let byteCount = pdfByteCountByType[chosen] else { return false }
            return byteCount <= PDFCaptureLimits.maxSessionPDFBytes
        }()

        // First PDF type in pasteboard order
        let firstPDFTypeOrder: [String] = firstItemTypeOrder.filter { knownPDFUTIs.contains($0) }

        let rtfByteCount: Int? = {
            guard hasRTF, let item = firstItem else { return nil }
            let rtfData = item.data(forType: .rtf)
                ?? item.data(forType: NSPasteboard.PasteboardType(rawValue: "public.rtf"))
            return rtfData?.count
        }()
        let htmlByteCount: Int? = {
            guard hasHTML, let item = firstItem else { return nil }
            let htmlData = item.data(forType: .html)
                ?? item.data(forType: NSPasteboard.PasteboardType(rawValue: "public.html"))
            return htmlData?.count
        }()
        let plainStringByteCount: Int? = {
            guard hasString, let item = firstItem else { return nil }
            let text = item.string(forType: .string)
                ?? item.string(forType: NSPasteboard.PasteboardType(rawValue: "public.utf8-plain-text"))
            return text?.utf8.count
        }()

        // Read a short plain-text preview (truncated for safety).
        let stringPreview: String? = {
            guard hasString else { return nil }
            let text = pb.string(forType: .string)
                ?? pb.string(forType: NSPasteboard.PasteboardType(rawValue: "public.utf8-plain-text"))
            guard let text, !text.isEmpty else { return nil }
            let maxLen = 200
            if text.count <= maxLen { return text }
            return String(text.prefix(maxLen)) + "…"
        }()

        // Derive a human-readable capture candidate label
        //
        // **Phase 19 — dead-code purge.** Previously the planner call below
        // omitted `imageData`/`imageUTI`, so the `case .image` arm was
        // unreachable: an image-bearing pasteboard was mislabeled as whatever
        // lower-priority candidate the planner fell through to. Image data is
        // now read and passed so the label reflects the real capture decision.
        let captureCandidate: String? = {
            // Read content for planner
            let reader = PasteboardReader(pasteboard: pb)
            let fileURLs = reader.readFileURLs()
            let url = reader.readURL()
            let image = reader.readImageData()
            let pdf = reader.readPDFData()
            let rtf = reader.readRTF()
            let html = reader.readHTML()
            let plain = reader.readPlainText()

            let candidate = ClipboardCapturePlanner.chooseCandidate(
                fileURLs: fileURLs,
                url: url,
                imageData: image?.data,
                imageUTI: image?.uti,
                pdfData: pdf?.data,
                rtfData: rtf,
                htmlData: html,
                plainText: plain
            )
            switch candidate {
            case .fileReference(let urls):
                return "fileReference (\(urls.count) url\(urls.count == 1 ? "" : "s"))"
            case .url(let urlStr):
                let truncated = urlStr.count > 60 ? String(urlStr.prefix(60)) + "…" : urlStr
                return "url (\(truncated))"
            case .image(_, let uti):
                return "image (\(uti))"
            case .richText(_, let text, _):
                let truncated = text.count > 40 ? String(text.prefix(40)) + "…" : text
                return "richText (\"\(truncated)\")"
            case .html(_, let text):
                let truncated = text.count > 40 ? String(text.prefix(40)) + "…" : text
                return "html (\"\(truncated)\")"
            case .plainText(let text):
                let truncated = text.count > 40 ? String(text.prefix(40)) + "…" : text
                return "plainText (\"\(truncated)\")"
            case .pdf:
                return "pdf"
            case .none:
                return "none"
            }
        }()

        return PasteboardDiagnosticSnapshot(
            changeCount: pb.changeCount,
            itemCount: items.count,
            itemTypes: itemTypes,
            hasString: hasString,
            hasURL: hasURL,
            hasFileURL: hasFileURL,
            hasRTF: hasRTF,
            hasHTML: hasHTML,
            hasImage: hasImage,
            hasPDF: hasPDF,
            pdfTypes: pdfTypes,
            pdfByteCountByType: pdfByteCountByType,
            chosenPDFType: chosenPDFType,
            pdfWithinSessionCap: pdfWithinSessionCap,
            firstPDFTypeOrder: firstPDFTypeOrder,
            imageTypes: imageTypes,
            imageByteCountByType: imageByteCountByType,
            chosenImageType: chosenImageType,
            imageWithinSessionCap: imageWithinSessionCap,
            rtfByteCount: rtfByteCount,
            htmlByteCount: htmlByteCount,
            plainStringByteCount: plainStringByteCount,
            firstItemTypeOrder: firstItemTypeOrder,
            firstItemImageTypeOrder: firstItemImageTypeOrder,
            stringPreview: stringPreview,
            captureCandidate: captureCandidate
        )
    }

    /// Convenience: return a formatted string of the current snapshot.
    @MainActor
    static func formattedSnapshot() -> String {
        snapshot().formatted()
    }
}
