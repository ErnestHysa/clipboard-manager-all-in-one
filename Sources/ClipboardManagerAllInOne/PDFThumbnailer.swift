import AppKit
import Foundation
import PDFKit

/// Generates small PNG thumbnails from PDF data for UI preview.
///
/// Uses PDFKit (Apple system framework). No third-party dependencies.
/// No file reads. No network. No OCR. No text extraction.
///
/// Thumbnails are capped at `PDFCaptureLimits.maxThumbnailDimension` (256px),
/// preserve aspect ratio, and are encoded as PNG.
///
/// All methods return nil gracefully for invalid or corrupt PDF data.
enum PDFThumbnailer {

    /// Generate a first-page PNG thumbnail from PDF data.
    ///
    /// - Parameter data: Raw PDF data.
    /// - Parameter maxDimension: Maximum width or height in points.
    ///   Defaults to `PDFCaptureLimits.maxThumbnailDimension`.
    /// - Returns: PNG-encoded thumbnail data, or nil if the PDF data
    ///   is invalid or the first page cannot be rendered.
    static func thumbnail(from data: Data, maxDimension: Int = PDFCaptureLimits.maxThumbnailDimension) -> Data? {
        guard !data.isEmpty else { return nil }

        guard let pdfDocument = PDFDocument(data: data), pdfDocument.pageCount > 0 else {
            return nil
        }

        guard let page = pdfDocument.page(at: 0) else { return nil }

        let pageBounds = page.bounds(for: .mediaBox)
        guard pageBounds.width > 0, pageBounds.height > 0 else { return nil }

        // Calculate scaled size preserving aspect ratio
        let scale: CGFloat
        if pageBounds.width >= pageBounds.height {
            scale = CGFloat(maxDimension) / pageBounds.width
        } else {
            scale = CGFloat(maxDimension) / pageBounds.height
        }

        // If the page is already smaller than maxDimension, render at native size
        let renderScale = min(scale, 1.0)

        let pixelWidth = Int(pageBounds.width * renderScale)
        let pixelHeight = Int(pageBounds.height * renderScale)
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }

        // Create a bitmap context for rendering
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)
        guard let bitmapContext = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else { return nil }

        // Fill white background (PDF pages are transparent by default)
        bitmapContext.setFillColor(CGColor.white)
        bitmapContext.fill(CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        // Draw the PDF page into the bitmap context
        // Save previous context, set bitmap as current, draw, then restore
        let previousContext = NSGraphicsContext.current
        let nsContext = NSGraphicsContext(cgContext: bitmapContext, flipped: false)
        NSGraphicsContext.current = nsContext
        page.draw(with: .mediaBox, to: bitmapContext)
        NSGraphicsContext.current = previousContext

        // Create CGImage from bitmap context
        guard let cgImage = bitmapContext.makeImage() else { return nil }

        // Convert to PNG data via NSBitmapImageRep
        let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
        return bitmapRep.representation(using: .png, properties: [:])
    }

    /// Get the page count from PDF data without fully rendering.
    ///
    /// - Parameter data: Raw PDF data.
    /// - Returns: The number of pages, or nil if the PDF data is invalid.
    static func pageCount(from data: Data) -> Int? {
        guard !data.isEmpty else { return nil }
        guard let pdfDocument = PDFDocument(data: data) else { return nil }
        let count = pdfDocument.pageCount
        return count > 0 ? count : nil
    }
}
