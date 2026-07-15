import CoreGraphics
import Testing
@testable import ImageGallery

struct ThumbnailRenderConfigurationTests {
    @Test func cacheQualityLimitsLargeRetinaCells() {
        #expect(
            ThumbnailRenderConfiguration.maxPixelSize(forDisplaySize: 360, quality: .low) == 256
        )
        #expect(
            ThumbnailRenderConfiguration.maxPixelSize(forDisplaySize: 360, quality: .medium) == 512
        )
        #expect(
            ThumbnailRenderConfiguration.maxPixelSize(forDisplaySize: 360, quality: .high) == 720
        )
    }

    @Test func cacheQualityDoesNotDecodeBelowMinimumThumbnailSize() {
        for quality in ThumbnailCacheQuality.allCases {
            #expect(
                ThumbnailRenderConfiguration.maxPixelSize(forDisplaySize: 80, quality: quality) == 256
            )
        }
    }

    @Test func cacheKeyUsesStableQualityBucketsDuringLayoutResize() {
        #expect(ThumbnailRenderConfiguration.cachePixelSize(quality: .low) == 256)
        #expect(ThumbnailRenderConfiguration.cachePixelSize(quality: .medium) == 512)
        #expect(ThumbnailRenderConfiguration.cachePixelSize(quality: .high) == 1024)
    }
}
