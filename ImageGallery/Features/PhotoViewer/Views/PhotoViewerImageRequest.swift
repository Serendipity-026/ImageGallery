//
//  PhotoViewerImageRequest.swift
//  ImageGallery
//

import CoreGraphics

enum PhotoViewerImageRequest {
    /// Browsing is deliberately preview-first: 2048 px keeps a normal macOS
    /// window sharp without decoding a camera original into memory.
    static let maxPixelSize: CGFloat = ThumbnailPixelTiers.preview
    /// Resize events arrive in point-sized increments, while ImageIO previews
    /// do not benefit from a separate decode for every few source pixels.
    /// Keeping requests on coarse, Retina-friendly tiers prevents a live
    /// window drag from repeatedly cancelling and restarting the same image.
    private static let previewPixelBucket: CGFloat = ThumbnailPixelTiers.small

    /// Requests enough pixels for a Retina-sized viewer without ever decoding
    /// a camera original. A wider window can therefore stay crisp on first
    /// display, while the upper bound keeps adjacent-photo prefetch bounded.
    static func maxPixelSize(for viewport: CGSize, backingScale: CGFloat = 2) -> CGFloat {
        let retinaRequirement = ceil(max(viewport.width, viewport.height) * backingScale)
        let requestedPixels = min(maxPixelSize * 2, max(maxPixelSize, retinaRequirement))
        return ceil(requestedPixels / previewPixelBucket) * previewPixelBucket
    }
}
