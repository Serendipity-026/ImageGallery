//
//  DocumentPageThumbnailComposer.swift
//  ImageGallery
//
//  Quick Look returns a rendition whose shape follows the format, not a page:
//  Markdown always comes back square, office documents come back with the
//  template page plus margins. Grid cells lay a thumbnail out at its intrinsic
//  aspect, so those mixed shapes make a row of documents look ragged and make
//  the same document look different in the grid and in the viewer.
//
//  This composer gives every document thumbnail the page shape the viewer uses
//  (A4 portrait, spreadsheet landscape, slide widescreen). A rendition that is
//  already page shaped is kept within the tier; other shapes fit a white page
//  and top-aligned, because a page starts at its top edge.
//

import CoreGraphics

nonisolated enum DocumentPageThumbnailComposer {
    /// Relative aspect difference below which Quick Look's own rendition is
    /// already page shaped. Keeps measured PDF pages untouched.
    static let aspectTolerance: CGFloat = 0.03

    /// Returns `image` shaped like a page of `aspect` (width / height) whose
    /// longest edge is `longestEdge` pixels. Degenerate input is returned
    /// unchanged so a broken document still shows whatever Quick Look produced.
    static func compose(_ image: CGImage, aspect: CGFloat, longestEdge: CGFloat) -> CGImage {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        guard longestEdge > 0,
              longestEdge.isFinite,
              aspect.isFinite,
              aspect > 0,
              width > 0,
              height > 0
        else { return image }

        let renditionAspect = width / height
        // A correctly shaped page can still be a full Retina render. Reuse it
        // only when both dimensions fit the disk and memory cache tier.
        if abs(renditionAspect - aspect) / aspect <= aspectTolerance,
           max(width, height) <= longestEdge { return image }

        let pageSize: CGSize
        if aspect >= 1 {
            pageSize = CGSize(width: longestEdge, height: (longestEdge / aspect).rounded())
        } else {
            pageSize = CGSize(width: (longestEdge * aspect).rounded(), height: longestEdge)
        }
        let pageWidth = max(1, pageSize.width)
        let pageHeight = max(1, pageSize.height)

        let scale = min(pageWidth / width, pageHeight / height)
        let drawSize = CGSize(
            width: max(1, (width * scale).rounded()),
            height: max(1, (height * scale).rounded())
        )
        // Core Graphics puts the origin at the bottom left; a page starts at
        // its top edge, so anchor the rendition to the page's top.
        let drawOrigin = CGPoint(
            x: ((pageWidth - drawSize.width) / 2).rounded(),
            y: pageHeight - drawSize.height
        )

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: Int(pageWidth),
            height: Int(pageHeight),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }

        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(origin: drawOrigin, size: drawSize))
        return context.makeImage() ?? image
    }
}
