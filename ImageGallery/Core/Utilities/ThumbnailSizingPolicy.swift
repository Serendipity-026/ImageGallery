//
//  ThumbnailSizingPolicy.swift
//  ImageGallery
//
//  Single source of truth for persisted controls, toolbar presets, and the
//  rendered grid's thumbnail-size contract.
//

import CoreGraphics

nonisolated enum ThumbnailSizingPolicy {
    static let minimum: CGFloat = 50
    static let maximum: CGFloat = 240

    static let presetSizes: [ThumbnailDensity: CGFloat] = [
        .minimum: 50,
        .compact: 70,
        .small: 110,
        .medium: 200,
        .large: 240,
    ]

    static var defaultSize: CGFloat {
        presetSizes[.medium] ?? 200
    }

    static func presetSize(for density: ThumbnailDensity) -> CGFloat {
        presetSizes[density] ?? defaultSize
    }

    static func clamp<T: BinaryFloatingPoint>(_ value: T) -> T {
        guard value.isFinite else { return T(defaultSize) }
        let bounded = min(max(value, T(minimum)), T(maximum))
        return presetSizes.values
            .map(T.init)
            .sorted()
            .min(by: { abs($0 - bounded) < abs($1 - bounded) }) ?? T(defaultSize)
    }
}
