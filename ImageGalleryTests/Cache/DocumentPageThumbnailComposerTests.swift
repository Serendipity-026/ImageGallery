//
//  DocumentPageThumbnailComposerTests.swift
//  ImageGalleryTests
//
//  Quick Look renditions arrive in different shapes per document format; the
//  composer is what makes every document thumbnail read as a page.
//

import AppKit
import CoreGraphics
import Testing

@testable import ImageGallery

struct DocumentPageThumbnailComposerTests {
    @Test func squareRenditionIsFittedToPortraitPage() throws {
        let source = try solidImage(width: 512, height: 512)
        let page = DocumentPageThumbnailComposer.compose(
            source,
            aspect: DocumentPageMetrics.portraitAspect,
            longestEdge: 512
        )

        #expect(page.height == 512)
        #expect(abs(CGFloat(page.width) / CGFloat(page.height) - DocumentPageMetrics.portraitAspect) < 0.01)
        // A page starts at its top edge: the rendition keeps the top, the page
        // body below it is filled with white.
        #expect(isContent(page, x: page.width / 2, y: 20))
        #expect(isWhite(page, x: page.width / 2, y: page.height - 10))
    }

    @Test func portraitRenditionKeepsMeasuredPageShape() throws {
        // Measured PDF pages arrive already page shaped within tolerance.
        let source = try solidImage(width: 362, height: 512)
        let page = DocumentPageThumbnailComposer.compose(
            source,
            aspect: DocumentPageMetrics.portraitAspect,
            longestEdge: 512
        )

        #expect(page.width == 362)
        #expect(page.height == 512)
    }

    @Test func alreadyPageShapedRenditionsStillRespectPixelBudget() throws {
        let source = try solidImage(width: 1024, height: 1448)
        for size in [256, 512, 1024] {
            let page = DocumentPageThumbnailComposer.compose(
                source, aspect: DocumentPageMetrics.portraitAspect, longestEdge: CGFloat(size)
            )
            #expect(page.height == size)
            #expect(abs(CGFloat(page.width) / CGFloat(page.height) - DocumentPageMetrics.portraitAspect) < 0.01)
            #expect(isContent(page, x: page.width / 2, y: page.height / 2))
        }
        let small = try solidImage(width: 181, height: 256)
        let original = DocumentPageThumbnailComposer.compose(
            small, aspect: DocumentPageMetrics.portraitAspect, longestEdge: 512
        )
        #expect(original === small)
    }

    @Test func landscapeRenditionGetsLandscapePage() throws {
        let source = try solidImage(width: 504, height: 380)
        let page = DocumentPageThumbnailComposer.compose(
            source,
            aspect: DocumentPageMetrics.landscapeAspect,
            longestEdge: 512
        )

        #expect(page.width == 512)
        #expect(page.height == 362)
        #expect(abs(CGFloat(page.width) / CGFloat(page.height) - DocumentPageMetrics.landscapeAspect) < 0.01)
    }

    @Test func longestEdgeScalesWithTheRequestedTier() throws {
        let source = try solidImage(width: 512, height: 512)
        let page = DocumentPageThumbnailComposer.compose(
            source,
            aspect: DocumentPageMetrics.portraitAspect,
            longestEdge: 128
        )

        #expect(page.height == 128)
        #expect(page.width == 91)
    }

    @Test func degenerateAspectLeavesTheRenditionAlone() throws {
        let source = try solidImage(width: 512, height: 512)
        for aspect in [CGFloat.nan, 0, -1] {
            let page = DocumentPageThumbnailComposer.compose(
                source,
                aspect: aspect,
                longestEdge: 512
            )
            #expect(page.width == 512)
            #expect(page.height == 512)
        }
    }

    // MARK: - Helpers

    private func solidImage(width: Int, height: Int) throws -> CGImage {
        let context = try #require(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
        context.setFillColor(CGColor(red: 0.85, green: 0.12, blue: 0.12, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try #require(context.makeImage())
    }

    private func color(of image: CGImage, x: Int, y: Int) -> NSColor? {
        let rep = NSBitmapImageRep(cgImage: image)
        guard let color = rep.colorAt(x: x, y: y) else { return nil }
        return color.usingColorSpace(.deviceRGB) ?? color
    }

    private func isWhite(_ image: CGImage, x: Int, y: Int) -> Bool {
        guard let color = color(of: image, x: x, y: y) else { return false }
        return color.redComponent > 0.97
            && color.greenComponent > 0.97
            && color.blueComponent > 0.97
    }

    private func isContent(_ image: CGImage, x: Int, y: Int) -> Bool {
        guard let color = color(of: image, x: x, y: y) else { return false }
        return color.redComponent > 0.6
            && color.greenComponent < 0.5
            && color.blueComponent < 0.5
    }
}
