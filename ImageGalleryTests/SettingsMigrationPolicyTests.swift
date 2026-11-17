//
//  SettingsMigrationPolicyTests.swift
//  ImageGalleryTests
//

import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct SettingsMigrationPolicyTests {
    @Test func historicalSizesMigrateToTheNearestSupportedTier() {
        // The supported scale is 110 / 142 / 175 / 207 / 240. Sizes written by
        // releases that offered 50 / 70 / 110 / 200 / 240 must land on a tier
        // that still exists, or the grid would render a density nobody can
        // select. 200 is no longer a tier, so it snaps to the nearest 207.
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(30) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(49) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(50) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(70) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(100) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(110) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(200) == 207)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(240) == 240)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(360) == 240)
    }

    @Test func outOfRangeSizesClampToSupportedBounds() {
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(-1) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(49.999) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(240.001) == 240)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(.greatestFiniteMagnitude) == 240)
    }

    @Test func nonFiniteSizesFallBackToExplainableDefault() {
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(.nan) == 175)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(.infinity) == 175)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(-.infinity) == 175)
    }

    @Test func settingsInitializationPersistsNormalizedSizeAndIsIdempotent() {
        let defaults = FakeUserDefaults()
        defaults.set(20.0, forKey: UserDefaultsKeys.thumbnailSize)

        let firstLaunch = UserSettings(defaults: defaults)
        #expect(firstLaunch.thumbnailSize == 110)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 110)

        let secondLaunch = UserSettings(defaults: defaults)
        #expect(secondLaunch.thumbnailSize == 110)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 110)
    }

    @Test func settingsInitializationNormalizesNonFinitePersistedSize() {
        let defaults = FakeUserDefaults()
        defaults.set(Double.nan, forKey: UserDefaultsKeys.thumbnailSize)

        let settings = UserSettings(defaults: defaults)

        #expect(settings.thumbnailSize == 175)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 175)
    }

    @Test func deprecatedPreferencesAreRemovedWithoutOverridingViewMode() {
        let defaults = FakeUserDefaults()
        defaults.set(ViewMode.list.rawValue, forKey: UserDefaultsKeys.viewModeRaw)
        for key in SettingsMigrationPolicy.deprecatedPreferenceKeys {
            defaults.set("legacy", forKey: key)
        }

        let settings = UserSettings(defaults: defaults)

        #expect(settings.appViewMode == .list)
        for key in SettingsMigrationPolicy.deprecatedPreferenceKeys {
            #expect(defaults.object(forKey: key) == nil)
        }
    }
}
