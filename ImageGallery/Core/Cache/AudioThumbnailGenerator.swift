import AppKit
import AVFoundation
import ImageIO

/// Keep metadata with the exact cached rendition. Evicting or replacing a
/// thumbnail also retires its duration and its artist label.
@MainActor
enum AudioThumbnailGenerator {
    final class Details {
        let duration: Double?
        let artist: String?
        let embedded: Bool

        init(duration: Double?, artist: String?, embedded: Bool) {
            self.duration = duration
            self.artist = artist
            self.embedded = embedded
        }
    }

    private static let metadata = NSMapTable<NSImage, Details>.weakToStrongObjects()
    private static let record = AudioRecordIcon.render()
    private static let failures = ThumbnailFailureCache()
    private static let unavailable = record.map {
        NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height))
    }

    static func details(of image: NSImage) -> Details? { metadata.object(forKey: image) }

    static func image(at url: URL, maxPixelSize: CGFloat) async -> NSImage? {
        guard maxPixelSize > 0, LibraryMediaKind.candidate(for: url) == .audio else { return nil }
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) { return cached }
        let attempt = await failures.begin(url, pixelSize: Int(maxPixelSize))
        guard !Task.isCancelled else { return nil }
        guard let attempt else { return unavailable }
        let firstDecode = PerformanceMetricsRecorder.shared.startupMilestone("FirstAudioDecodeStart")
        defer {
            if firstDecode { PerformanceMetricsRecorder.shared.startupMilestone("FirstAudioDecodeEnd") }
        }
        let asset = AVURLAsset(url: url)
        let duration = (try? await asset.load(.duration))?.seconds
        guard !Task.isCancelled else { return nil }
        let metadataItems = try? await asset.load(.commonMetadata)
        guard !Task.isCancelled else { return nil }
        // A generic record for an unreadable source must never become a
        // successful rendition that hides artwork after the file returns.
        if duration == nil && metadataItems == nil {
            await failures.record(attempt)
            return unavailable
        }
        let items = metadataItems ?? []
        let artistItem = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtist).first
        let artist = try? await artistItem?.load(.stringValue)
        let art = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first
        var bitmap: CGImage?
        if let data = try? await art?.load(.dataValue), !Task.isCancelled {
            bitmap = await artwork(data, limit: Int(min(maxPixelSize, 1024)))
        }
        guard !Task.isCancelled, let frame = bitmap ?? record else { return nil }
        let image = NSImage(cgImage: frame, size: NSSize(width: frame.width, height: frame.height))
        metadata.setObject(Details(duration: duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil },
                                   artist: artist?.trimmingCharacters(in: .whitespacesAndNewlines),
                                   embedded: bitmap != nil), forKey: image)
        ThumbnailCache.shared.set(image, url: url, maxPixelSize: maxPixelSize,
                                  cost: bitmap == nil ? 512 : frame.bytesPerRow * frame.height)
        return image
    }

    nonisolated private static func artwork(_ data: Data, limit: Int) async -> CGImage? {
        guard !Task.isCancelled, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: limit,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary)
    }
}

/// A single shared placeholder bitmap for untagged audio, independent of the
/// current appearance so that a transition always carries identical pixels.
private enum AudioRecordIcon {
    static func render() -> CGImage? {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let c = CGContext(data: nil, width: 640, height: 640, bitsPerComponent: 8, bytesPerRow: 0,
                                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.scaleBy(x: 2, y: 2)
        let center = CGPoint(x: 160, y: 160)
        func circle(_ r: CGFloat) -> CGRect { CGRect(x: 160-r, y: 160-r, width: r*2, height: r*2) }
        func gradient(_ colors: [CGColor], _ a: CGPoint, _ b: CGPoint) {
            if let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil) {
                c.drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
        func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
            CGColor(red: r, green: g, blue: b, alpha: 1)
        }
        gradient([rgb(0.37, 0.45, 0.49), rgb(0.15, 0.21, 0.26)], CGPoint(x: 0, y: 320), CGPoint(x: 320, y: 0))
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -5), blur: 14, color: CGColor(gray: 0, alpha: 0.36))
        c.setFillColor(rgb(0.08, 0.09, 0.11))
        c.fillEllipse(in: circle(130))
        c.restoreGState()
        c.saveGState()
        c.addEllipse(in: circle(128))
        c.clip()
        let ink = rgb(0.065, 0.075, 0.09)
        let shine = rgb(0.25, 0.27, 0.29)
        gradient([ink, shine, ink, ink, shine, ink], CGPoint(x: 94, y: 256), CGPoint(x: 226, y: 64))
        c.setLineWidth(0.65)
        for r in stride(from: 53, through: 126, by: 2) {
            c.setStrokeColor(CGColor(gray: 0, alpha: r % 9 == 0 ? 0.55 : 0.26))
            c.strokeEllipse(in: circle(CGFloat(r)))
        }
        c.restoreGState()
        c.setFillColor(rgb(0.92, 0.65, 0.47))
        c.fillEllipse(in: circle(47))
        c.setStrokeColor(CGColor(gray: 0, alpha: 0.16))
        c.strokeEllipse(in: circle(39))
        c.setFillColor(ink)
        c.fillEllipse(in: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10))
        return c.makeImage()
    }
}
