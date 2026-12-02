//
//  ThumbnailSizingPolicyTests.swift
//  ImageGalleryTests
//


import CoreGraphics
import Testing
@testable import ImageGallery

@MainActor
struct ThumbnailSizingPolicyTests {
    @Test func exposesOneStableSizingContract() {
        #expect(ThumbnailSizingPolicy.minimum == 110)
        #expect(ThumbnailSizingPolicy.maximum == 240)
        #expect(ThumbnailSizingPolicy.defaultSize == 175)
    }

    @Test func everyPresetIsUniqueOrderedAndWithinBounds() {
        let sizes = ThumbnailDensity.allCases.map(ThumbnailSizingPolicy.presetSize)

        #expect(sizes == [110, 142, 175, 207, 240])
        #expect(Set(sizes).count == sizes.count)
        #expect(sizes.allSatisfy {
            $0 >= ThumbnailSizingPolicy.minimum && $0 <= ThumbnailSizingPolicy.maximum
        })
        #expect(zip(sizes, sizes.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test func clampPreservesValidValuesAndConstrainsBounds() {
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(20)) == 110)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(50)) == 110)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(70)) == 110)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(100)) == 110)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(180)) == 180)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(240)) == 240)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat(500)) == 240)
    }

    @Test func sliderSnapsOnlyNearPresets() {
        #expect(ThumbnailSizingPolicy.snapped(173) == 175)
        #expect(ThumbnailSizingPolicy.snapped(179) == 175)
        #expect(ThumbnailSizingPolicy.snapped(180) == 180)
        #expect(ThumbnailSizingPolicy.snapped(140) == 142)
        #expect(ThumbnailSizingPolicy.snapped(10) == 110)
        #expect(ThumbnailSizingPolicy.snapped(500) == 240)
        #expect(ThumbnailSizingPolicy.snapped(.nan) == 175)
        #expect(ThumbnailDensity.larger(than: 230) == .extraLarge)
        #expect(ThumbnailDensity.smaller(than: 120) == .extraSmall)
    }

    @Test func clampNormalizesNonFiniteValuesToDefault() {
        #expect(ThumbnailSizingPolicy.clamp(CGFloat.nan) == 175)
        #expect(ThumbnailSizingPolicy.clamp(CGFloat.infinity) == 175)
        #expect(ThumbnailSizingPolicy.clamp(-CGFloat.infinity) == 175)
    }

    @Test func settingsClampAndPersistDirectWrites() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)

        settings.thumbnailSize = 20
        #expect(settings.thumbnailSize == 110)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 110)

        settings.thumbnailSize = 500
        #expect(settings.thumbnailSize == 240)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 240)
    }

    @Test func settingsSelectionAndRenderedSizeShareEveryPreset() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)

        for density in ThumbnailDensity.allCases {
            settings.thumbnailSize = Double(density.size)
            #expect(ThumbnailDensity.nearest(to: CGFloat(settings.thumbnailSize)) == density)
            #expect(CGFloat(settings.thumbnailSize) == density.size)
            #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == Double(density.size))
        }
    }
}
