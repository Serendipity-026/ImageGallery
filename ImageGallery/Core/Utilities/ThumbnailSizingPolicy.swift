//
//  ThumbnailSizingPolicy.swift
//  ImageGallery
//
//  Single source of truth for persisted controls, toolbar presets, and the
//  rendered grid's thumbnail-size contract.
//

import CoreGraphics

nonisolated enum ThumbnailSizingPolicy {
    static let minimum: CGFloat = 110
    static let maximum: CGFloat = 240

    static let presetSizes: [ThumbnailDensity: CGFloat] = [
        .extraSmall: 110,
        .small: 142,
        .medium: 175,
        .large: 207,
        .extraLarge: 240,
    ]

    static var defaultSize: CGFloat {
        presetSizes[.medium] ?? 175
    }

    static func presetSize(for density: ThumbnailDensity) -> CGFloat {
        presetSizes[density] ?? defaultSize
    }

    static func clamp<T: BinaryFloatingPoint>(_ value: T) -> T {
        guard value.isFinite else { return T(defaultSize) }
        return min(max(value, T(minimum)), T(maximum))
    }

    static func snapped(_ value: Double, tolerance: Double = 4) -> Double {
        let bounded = clamp(value)
        let nearest = presetSizes.values.map(Double.init).min { abs($0 - bounded) < abs($1 - bounded) }
        guard let nearest, abs(nearest - bounded) <= max(0, tolerance) else { return bounded }
        return nearest
    }
}
