//
//  DocumentThumbnailGenerator.swift
//  ImageGallery
//
//  Native Markdown and PDF covers, plus Quick Look for other documents.
//  A document should read as the page it contains, not as a generic symbol.
//

import AppKit
import Foundation
import QuickLookThumbnailing
import PDFKit
import os

/// Bounds PDF and Quick Look thumbnail work. Quick Look renders in its own
/// service process; keeping two in flight bounds the memory and CPU a fast
/// scroll through a document folder can create.
private actor DocumentThumbnailLimiter {
    static let shared = DocumentThumbnailLimiter()

    private let limit = 2
    private var running = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        if running < limit {
            running += 1
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func release() {
        if waiters.isEmpty {
            running = max(0, running - 1)
        } else {
            // Hand the slot straight to the next waiter; `running` is unchanged.
            waiters.removeFirst().resume()
        }
    }
}

/// First-page thumbnails for documents in the library.
///
/// Renditions are normalized to a `ThumbnailPixelTiers` bucket so a grid cell,
/// a list row, a filmstrip thumbnail, and an album cover of the same file share
/// one rendition. Successes are written to the same in-memory and disk caches
/// as photo thumbnails; failures are remembered briefly so a broken document
/// cannot keep re-entering Quick Look while the user scrolls.
@MainActor
enum DocumentThumbnailGenerator {
    private static let failures = ThumbnailFailureCache()

    /// Returns a page thumbnail for `url`, or nil when the file is not a
    /// document or the renderer cannot produce its first page.
    static func image(at url: URL, maxPixelSize: CGFloat, allowOtherFiles: Bool = false) async -> NSImage? {
        let document = LibraryMediaKind.candidate(for: url) == .document
        guard maxPixelSize > 0, document || (allowOtherFiles && url.isFileURL)
        else { return nil }

        let tier = CGFloat(ThumbnailPixelTiers.bucket(for: maxPixelSize))
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: tier) {
            return cached
        }
        if let diskImage = await DiskThumbnailCache.shared.loadCover(for: url, tier: tier) {
            guard !Task.isCancelled else { return nil }
            ThumbnailCache.shared.set(diskImage, url: url, maxPixelSize: tier)
            return diskImage
        }
        guard let attempt = await failures.begin(url, pixelSize: Int(tier)),
              !Task.isCancelled else { return nil }
        return await renderCover(url: url, isDocument: document, tier: tier, attempt: attempt)
    }

    /// Renders a cover after the caches missed and a failure attempt started.
    private static func renderCover(
        url: URL,
        isDocument: Bool,
        tier: CGFloat,
        attempt: ThumbnailFailureCache.Attempt
    ) async -> NSImage? {
        let firstDecode = PerformanceMetricsRecorder.shared.startupMilestone("FirstDocumentDecodeStart")
        defer {
            if firstDecode { PerformanceMetricsRecorder.shared.startupMilestone("FirstDocumentDecodeEnd") }
        }
        // Markdown is typeset by the app in the viewer. Render its first page
        // with the same block view here, so the thumbnail and the page the
        // transition lands on are the same layout rather than Quick Look's
        // sheet being replaced by the app's page.
        if let markdown = await markdownCover(url, tier: tier) {
            guard !Task.isCancelled else { return nil }
            return cache(markdown, for: url, tier: tier, revision: attempt.revision)
        }
        guard let frame = await systemCover(url: url, tier: tier, attempt: attempt) else { return nil }
        return cacheRendition(frame, url: url, tier: tier, attempt: attempt, isDocument: isDocument)
    }

    /// Typeset cover for Markdown files, or nil when another renderer applies.
    private static func markdownCover(_ url: URL, tier: CGFloat) async -> CGImage? {
        guard isMarkdown(url), let renderCover = TypesetDocumentCoverRenderer.markdown else { return nil }
        return await renderCover(url, tier)
    }

    /// Renders through PDFKit or Quick Look while holding one limiter slot.
    private static func systemCover(
        url: URL,
        tier: CGFloat,
        attempt: ThumbnailFailureCache.Attempt
    ) async -> CGImage? {
        await DocumentThumbnailLimiter.shared.acquire()
        guard !Task.isCancelled else {
            await DocumentThumbnailLimiter.shared.release()
            return nil
        }
        let isPDF = url.pathExtension.lowercased() == "pdf"
        let rendered: CGImage?
        if isPDF {
            rendered = await Task.detached(priority: .userInitiated) {
                pdfCover(at: url, longestEdge: tier)
            }.value
        } else {
            rendered = await quickLookCover(url: url, tier: tier)
        }
        await DocumentThumbnailLimiter.shared.release()
        guard !Task.isCancelled else { return nil }
        guard let rendered else {
            await failures.record(attempt)
            if !isPDF {
                Logger.cache.debug(
                    "Document thumbnail unavailable: \(url.lastPathComponent, privacy: .private)"
                )
            }
            return nil
        }
        return rendered
    }

    /// Quick Look takes points plus a scale; ask for exactly `tier` pixels.
    private static func quickLookCover(url: URL, tier: CGFloat) async -> CGImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: tier / 2, height: tier / 2),
            scale: 2,
            representationTypes: .thumbnail
        )
        return await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                continuation.resume(returning: representation?.cgImage)
            }
        }
    }

    /// Non-document Quick Look thumbnails retain their native shape; document
    /// pages are composed onto the paper aspect before caching.
    private static func cacheRendition(
        _ frame: CGImage,
        url: URL,
        tier: CGFloat,
        attempt: ThumbnailFailureCache.Attempt,
        isDocument: Bool
    ) -> NSImage {
        guard isDocument else {
            return cache(frame, for: url, tier: tier, revision: attempt.revision)
        }
        let rendition = DocumentPageThumbnailComposer.compose(
            frame,
            aspect: DocumentPaperAspect.aspect(for: url),
            longestEdge: tier
        )
        return cache(rendition, for: url, tier: tier, revision: attempt.revision)
    }

    nonisolated static func pdfCover(at url: URL, longestEdge: CGFloat) -> CGImage? {
        guard longestEdge.isFinite, longestEdge >= 1,
              let document = PDFDocument(url: url), !document.isLocked,
              let page = document.page(at: 0), let ref = page.pageRef else { return nil }
        let box = page.bounds(for: .mediaBox)
        guard box.width > 0, box.height > 0 else { return nil }
        let rotated = page.rotation % 180 != 0
        let scale = longestEdge / max(box.width, box.height)
        let width = max(1, Int(((rotated ? box.height : box.width) * scale).rounded()))
        let height = max(1, Int(((rotated ? box.width : box.height) * scale).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        drawPaper(ref, in: rect, context: context)
        return context.makeImage()
    }

    nonisolated static func drawPaper(_ ref: CGPDFPage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: rect)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(rect)
        // getDrawingTransform can center a small page at 1:1 when the
        // destination is larger. Apply PDFKit's actual zoom separately.
        let media = ref.getBoxRect(.mediaBox)
        let rotated = ref.rotationAngle % 180 != 0
        let size = rotated ? CGSize(width: media.height, height: media.width) : media.size
        guard size.width > 0, size.height > 0 else { return }
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / size.width, y: rect.height / size.height)
        context.concatenate(ref.getDrawingTransform(.mediaBox, rect: CGRect(origin: .zero, size: size),
                                                    rotate: 0, preserveAspectRatio: true))
        context.drawPDFPage(ref)
    }

    private static func isMarkdown(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ext == "md" || ext == "markdown"
    }

    // Use the same bounded pixels for storage, display and accounting.
    // AppKit may report a scale-dependent representation size on Retina.
    private static func cache(
        _ frame: CGImage,
        for url: URL,
        tier: CGFloat,
        revision: LocalFileRevision?
    ) -> NSImage {
        let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
        ThumbnailCache.shared.set(
            image, url: url, maxPixelSize: tier,
            cost: max(frame.width * 4, frame.bytesPerRow) * frame.height
        )
        DiskThumbnailCache.shared.storeCover(frame, for: url, tier: tier, revision: revision)
        return image
    }

    /// Warms the small tier for a freshly imported batch.
    static func prefetch(urls: [URL]) async {
        for url in urls {
            guard !Task.isCancelled else { return }
            _ = await image(at: url, maxPixelSize: ThumbnailPixelTiers.small)
        }
    }
}
