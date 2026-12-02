//
//  DocumentThumbnailGenerator.swift
//  ImageGallery
//
//  Quick Look thumbnails for library documents (PDF, Office, Markdown).
//  A document should read as the page it contains, not as a generic symbol.
//

import AppKit
import Foundation
import QuickLookThumbnailing
import os

/// Serializes Quick Look thumbnail requests. Quick Look renders in its own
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

/// Quick Look thumbnails for documents in the library.
///
/// Renditions are normalized to a `ThumbnailPixelTiers` bucket so a grid cell,
/// a list row, a filmstrip thumbnail, and an album cover of the same file share
/// one rendition. Successes are written to the same in-memory and disk caches
/// as photo thumbnails; failures are remembered briefly so a broken document
/// cannot keep re-entering Quick Look while the user scrolls.
@MainActor
enum DocumentThumbnailGenerator {
    private struct FailureKey: Hashable {
        let path: String
        let pixelSize: Int
    }

    private static var failures: [FailureKey: Date] = [:]
    private static let failureTTL: TimeInterval = 600

    /// Returns a page thumbnail for `url`, or nil when the file is not a
    /// document or Quick Look cannot render it.
    static func image(at url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard maxPixelSize > 0,
              LibraryMediaKind.candidate(for: url) == .document
        else { return nil }

        let tier = CGFloat(ThumbnailPixelTiers.bucket(for: maxPixelSize))
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: tier) {
            return cached
        }
        if let diskImage = DiskThumbnailCache.shared.image(for: url, maxPixelSize: tier) {
            ThumbnailCache.shared.set(diskImage, url: url, maxPixelSize: tier)
            return diskImage
        }

        let key = FailureKey(path: url.standardizedFileURL.path, pixelSize: Int(tier))
        if let failedAt = failures[key], Date().timeIntervalSince(failedAt) < failureTTL {
            return nil
        }

        // Markdown is typeset by the app in the viewer. Render its first page
        // with the same block view here, so the thumbnail and the page the
        // transition lands on are the same layout rather than Quick Look's
        // sheet being replaced by the app's page.
        if isMarkdown(url),
           let rendered = await MarkdownPageThumbnailRenderer.image(at: url, maxPixelSize: tier) {
            guard !Task.isCancelled else { return nil }
            cache(rendered, for: url, tier: tier)
            return rendered
        }

        // Quick Look decides the rendition shape per format (Markdown comes
        // back square, office formats include their margins). Cells lay a
        // thumbnail out at its intrinsic aspect, so normalize to the page shape
        // the viewer already uses; otherwise a row of documents is ragged.
        let pageAspect = DocumentPaperAspect.aspect(for: url)

        await DocumentThumbnailLimiter.shared.acquire()
        guard !Task.isCancelled else {
            await DocumentThumbnailLimiter.shared.release()
            return nil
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
            failures[key] = Date()
            Logger.cache.debug(
                "Document thumbnail unavailable: \(url.lastPathComponent, privacy: .private)"
            )
            return nil
        }

        failures[key] = nil
        let rendition = DocumentPageThumbnailComposer.compose(
            cgImage,
            aspect: pageAspect,
            longestEdge: tier
        )
        let image = NSImage(
            cgImage: rendition,
            size: NSSize(width: rendition.width, height: rendition.height)
        )
        cache(
            image,
            for: url,
            tier: tier,
            cost: rendition.bytesPerRow * rendition.height
        )
        return image
    }

    private static func isMarkdown(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ext == "md" || ext == "markdown"
    }

    private static func cache(
        _ image: NSImage,
        for url: URL,
        tier: CGFloat,
        cost: Int? = nil
    ) {
        let estimatedCost = cost ?? image.representations.reduce(0) { total, representation in
            total + representation.pixelsWide * representation.pixelsHigh * 4
        }
        ThumbnailCache.shared.set(
            image,
            url: url,
            maxPixelSize: tier,
            cost: estimatedCost
        )
        DiskThumbnailCache.shared.store(image, for: url, maxPixelSize: tier)
    }

    /// Warms the small tier for a freshly imported batch.
    static func prefetch(urls: [URL]) async {
        for url in urls {
            guard !Task.isCancelled else { return }
            _ = await image(at: url, maxPixelSize: ThumbnailPixelTiers.small)
        }
    }
}
