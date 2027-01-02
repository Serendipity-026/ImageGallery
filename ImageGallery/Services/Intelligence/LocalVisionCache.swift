//
//  LocalVisionCache.swift
//  ImageGallery
//
//  Per-session cache for local Vision feature prints, aesthetics scores, and preview signals.
//

import Foundation
import ImageIO
import Vision

nonisolated struct VisionInput: Hashable, Sendable {
    let id: UUID
    let url: URL
    let hash: String?
}

nonisolated enum LocalVisionError: Error { case invalidImage, changed }

nonisolated struct PreviewSignals: Sendable {
    let edge: Double
    let shadows: Double
    let highlights: Double

    // Mean absolute difference across horizontal and vertical neighbours.
    // This also responds to texture and noise, not just focus.
    init(pixels: [UInt8], width: Int) throws {
        guard width > 0, !pixels.isEmpty, pixels.count.isMultiple(of: width) else {
            throw LocalVisionError.invalidImage
        }
        var delta = 0
        var pairs = 0
        var low = 0
        var high = 0
        for (i, pixel) in pixels.enumerated() {
            if i.isMultiple(of: width) {
                try Task.checkCancellation()
            } else {
                delta += abs(Int(pixel) - Int(pixels[i - 1]))
                pairs += 1
            }
            if i >= width {
                delta += abs(Int(pixel) - Int(pixels[i - width]))
                pairs += 1
            }
            if pixel <= 5 { low += 1 }
            if pixel >= 250 { high += 1 }
        }
        edge = Double(delta) / Double(max(1, pairs) * 255)
        shadows = Double(low) / Double(pixels.count)
        highlights = Double(high) / Double(pixels.count)
    }

    init(image: CGImage) throws {
        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height)
        try pixels.withUnsafeMutableBytes { bytes in
            guard let space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2),
                let context = CGContext(
                    data: bytes.baseAddress, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width,
                    space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { throw LocalVisionError.invalidImage }
            let bounds = CGRect(x: 0, y: 0, width: width, height: height)
            context.setFillColor(gray: 0.5, alpha: 1)
            context.fill(bounds)
            context.draw(image, in: bounds)
        }
        try self.init(pixels: pixels, width: width)
    }
}

nonisolated struct LocalVisionResult: Sendable {
    let features: FeaturePrintObservation
    let score: Float
    let signals: PreviewSignals
    let width: Int
    let height: Int
}

/// One inspector session. Preview settings and algorithm are fixed for its lifetime.
actor LocalVisionCache {
    private struct Version: Equatable, Sendable {
        let input: VisionInput
        let modified: Date
        let size: Int
        let inode: UInt64

        init(_ input: VisionInput) throws {
            guard input.url.isFileURL else { throw LocalVisionError.invalidImage }
            let attributes = try FileManager.default.attributesOfItem(atPath: input.url.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular,
                let modified = attributes[.modificationDate] as? Date,
                let size = attributes[.size] as? NSNumber,
                let inode = attributes[.systemFileNumber] as? NSNumber
            else { throw LocalVisionError.invalidImage }
            self.input = input
            self.modified = modified
            self.size = size.intValue
            self.inode = inode.uint64Value
        }
    }

    private var entries: [(Version, LocalVisionResult)] = []
    private var generation = 0
    var count: Int { entries.count }

    func clear() {
        generation += 1
        entries.removeAll()
    }

    func analyze(_ input: VisionInput) async throws -> LocalVisionResult {
        try Task.checkCancellation()
        let version = try Version(input)
        if let index = entries.firstIndex(where: { $0.0 == version }) {
            let hit = entries.remove(at: index)
            entries.append(hit)
            return hit.1
        }
        entries.removeAll { $0.0.input.id == input.id }
        let ticket = generation
        let image = try preview(input.url)
        try Task.checkCancellation()
        let features = try await GenerateImageFeaturePrintRequest().perform(on: image)
        try Task.checkCancellation()
        let score = try await CalculateImageAestheticsScoresRequest().perform(on: image).overallScore
        guard score.isFinite, features.elementCount > 0 else { throw LocalVisionError.invalidImage }
        let result = try LocalVisionResult(
            features: features, score: score, signals: PreviewSignals(image: image),
            width: image.width, height: image.height)
        try Task.checkCancellation()
        guard ticket == generation else { throw CancellationError() }
        guard try Version(input) == version else { throw LocalVisionError.changed }
        entries.removeAll { $0.0.input.id == input.id }
        entries.append((version, result))
        if entries.count > 32 { entries.removeFirst() }
        return result
    }

    private func preview(_ url: URL) throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 512,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
            image.width <= 512, image.height <= 512
        else { throw LocalVisionError.invalidImage }
        return image
    }
}
