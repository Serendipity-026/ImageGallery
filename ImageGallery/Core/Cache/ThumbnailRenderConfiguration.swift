import CoreGraphics

/// Maps a display cell and the user's quality preference to an efficient
/// decode size. Image decoding remains asynchronous; this only controls the
/// maximum detail retained in the thumbnail cache.
enum ThumbnailRenderConfiguration {
    static func maxPixelSize(
        forDisplaySize displaySize: CGFloat,
        quality: ThumbnailCacheQuality,
        displayScale: CGFloat = 2
    ) -> CGFloat {
        let retinaRequirement = max(ThumbnailPixelTiers.small, ceil(displaySize * displayScale))
        return min(CGFloat(quality.pixelSize), retinaRequirement)
    }

    /// The decode/cache key intentionally follows the user's three quality
    /// tiers instead of every transient layout width. A split-view resize can
    /// otherwise create dozens of near-identical ImageIO requests and make
    /// cells briefly return to their placeholders.
    static func cachePixelSize(quality: ThumbnailCacheQuality) -> CGFloat {
        CGFloat(quality.pixelSize)
    }
}
