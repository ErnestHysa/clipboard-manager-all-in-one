import AppKit
import Foundation

/// Generates small PNG thumbnails from image data for UI preview.
///
/// Uses NSImage / CGImage APIs available in AppKit. No third-party
/// dependencies. No file reads. No network. No OCR.
///
/// Thumbnails are capped at `ImageCaptureLimits.maxThumbnailDimension` (256px),
/// preserve aspect ratio, and are encoded as PNG.
///
/// All methods return nil gracefully for invalid or unsupported image data.
enum ImageThumbnailer {

    /// Generate a PNG thumbnail from image data.
    ///
    /// - Parameter data: Raw image data (TIFF, PNG, JPEG).
    /// - Parameter maxDimension: Maximum width or height in points.
    ///   Defaults to `ImageCaptureLimits.maxThumbnailDimension`.
    /// - Returns: PNG-encoded thumbnail data, or nil if the image data
    ///   is invalid or unsupported.
    static func thumbnail(from data: Data, maxDimension: Int = ImageCaptureLimits.maxThumbnailDimension) -> Data? {
        guard !data.isEmpty else { return nil }

        // Load image from data
        guard let image = NSImage(data: data), image.isValid else {
            return nil
        }

        // Get pixel dimensions
        guard let tiffRep = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffRep) else {
            // Fallback: use NSImage size (points), less accurate but available
            let ptSize = image.size
            guard ptSize.width > 0, ptSize.height > 0 else { return nil }

            return createThumbnail(from: image, maxDimension: maxDimension)
        }

        let pixelWidth = bitmapRep.pixelsWide
        let pixelHeight = bitmapRep.pixelsHigh

        // If image is already small enough, just convert to PNG
        if pixelWidth <= maxDimension && pixelHeight <= maxDimension {
            return pngData(from: image)
        }

        return createThumbnail(from: image, maxDimension: maxDimension)
    }

    /// Get image dimensions from data without fully decoding.
    /// Returns (width, height) in pixels, or nil if the data is invalid.
    static func dimensions(from data: Data) -> (width: Int, height: Int)? {
        guard !data.isEmpty else { return nil }

        // Try NSBitmapImageRep first (most accurate)
        if let tiffRep = NSImage(data: data)?.tiffRepresentation,
           let bitmapRep = NSBitmapImageRep(data: tiffRep) {
            let w = bitmapRep.pixelsWide
            let h = bitmapRep.pixelsHigh
            if w > 0, h > 0 { return (w, h) }
        }

        // Fallback to NSImage point size
        if let image = NSImage(data: data), image.isValid {
            let size = image.size
            if size.width > 0, size.height > 0 {
                // NSImage size is in points; for screen-res images this
                // is often close to pixel dimensions
                return (Int(size.width), Int(size.height))
            }
        }

        return nil
    }

    // MARK: - Private

    /// Create a scaled-down thumbnail as PNG data.
    private static func createThumbnail(from image: NSImage, maxDimension: Int) -> Data? {
        let origSize = image.size
        guard origSize.width > 0, origSize.height > 0 else { return nil }

        // Calculate scaled size preserving aspect ratio
        let scale: CGFloat
        if origSize.width >= origSize.height {
            scale = CGFloat(maxDimension) / origSize.width
        } else {
            scale = CGFloat(maxDimension) / origSize.height
        }

        // If scale >= 1, no downscaling needed
        let scaledWidth: CGFloat
        let scaledHeight: CGFloat
        if scale >= 1.0 {
            scaledWidth = origSize.width
            scaledHeight = origSize.height
        } else {
            scaledWidth = origSize.width * scale
            scaledHeight = origSize.height * scale
        }

        let thumbnailSize = NSSize(width: scaledWidth, height: scaledHeight)

        // Create a new NSImage at the target size
        let thumbnail = NSImage(size: thumbnailSize)
        thumbnail.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: thumbnailSize),
                   from: NSRect(origin: .zero, size: origSize),
                   operation: .copy, fraction: 1.0)
        thumbnail.unlockFocus()

        // Convert to PNG data
        return pngData(from: thumbnail)
    }

    /// Convert an NSImage to PNG data.
    private static func pngData(from image: NSImage) -> Data? {
        guard let tiffData = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData) else {
            return nil
        }
        return bitmapRep.representation(using: .png, properties: [:])
    }
}
