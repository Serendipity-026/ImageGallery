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
        let firstDecode = PerformanceMetricsRecorder.shared.startupMilestone("FirstDocumentDecodeStart")
        defer {
            if firstDecode { PerformanceMetricsRecorder.shared.startupMilestone("FirstDocumentDecodeEnd") }
        }
        // Markdown is typeset by the app in the viewer. Render its first page
        // with the same block view here, so the thumbnail and the page the
        // transition lands on are the same layout rather than Quick Look's
        // sheet being replaced by the app's page.
        if isMarkdown(url),
           let renderCover = TypesetDocumentCoverRenderer.markdown,
           let rendered = await renderCover(url, tier) {
            guard !Task.isCancelled else { return nil }
            return cache(rendered, for: url, tier: tier, revision: attempt.revision)
        }

        await DocumentThumbnailLimiter.shared.acquire()
        guard !Task.isCancelled else {
            await DocumentThumbnailLimiter.shared.release()
            return nil
        }

        if url.pathExtension.lowercased() == "pdf" {
            let page = await Task.detached(priority: .userInitiated) {
                pdfCover(at: url, longestEdge: tier)
            }.value
            await DocumentThumbnailLimiter.shared.release()
            guard !Task.isCancelled else { return nil }
            guard let page else {
                await failures.record(attempt)
                return nil
            }
            return cache(page, for: url, tier: tier, revision: attempt.revision)
        }

        // Quick Look takes points plus a scale; ask for exactly `tier` pixels.
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: tier / 2, height: tier / 2),
            scale: 2,
            representationTypes: .thumbnail
        )
        let cgImage: CGImage? = await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                continuation.resume(returning: representation?.cgImage)
            }
        }
        await DocumentThumbnailLimiter.shared.release()

        guard !Task.isCancelled else { return nil }
        guard let cgImage else {
            await failures.record(attempt)
            Logger.cache.debug(
                "Document thumbnail unavailable: \(url.lastPathComponent, privacy: .private)"
            )
            return nil
        }

        // Non-document Quick Look thumbnails retain their native shape.
        guard document else { return cache(cgImage, for: url, tier: tier, revision: attempt.revision) }
        let rendition = DocumentPageThumbnailComposer.compose(
            cgImage,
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
