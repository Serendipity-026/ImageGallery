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
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(30) == 50)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(49) == 50)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(50) == 50)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(70) == 70)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(100) == 110)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(200) == 200)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(240) == 240)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(360) == 240)
    }

    @Test func outOfRangeSizesClampToSupportedBounds() {
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(-1) == 50)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(49.999) == 50)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(240.001) == 240)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(.greatestFiniteMagnitude) == 240)
    }

    @Test func nonFiniteSizesFallBackToExplainableDefault() {
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(.nan) == 200)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(.infinity) == 200)
        #expect(SettingsMigrationPolicy.normalizedThumbnailSize(-.infinity) == 200)
    }

    @Test func settingsInitializationPersistsNormalizedSizeAndIsIdempotent() {
        let defaults = FakeUserDefaults()
        defaults.set(20.0, forKey: UserDefaultsKeys.thumbnailSize)

        let firstLaunch = UserSettings(defaults: defaults)
        #expect(firstLaunch.thumbnailSize == 50)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 50)

        let secondLaunch = UserSettings(defaults: defaults)
        #expect(secondLaunch.thumbnailSize == 50)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 50)
    }

    @Test func settingsInitializationNormalizesNonFinitePersistedSize() {
        let defaults = FakeUserDefaults()
        defaults.set(Double.nan, forKey: UserDefaultsKeys.thumbnailSize)

        let settings = UserSettings(defaults: defaults)

        #expect(settings.thumbnailSize == 200)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 200)
    }

    @Test func deprecatedPreferencesAreRemovedWithoutOverridingViewMode() {
        let defaults = FakeUserDefaults()
        defaults.set(ViewMode.timeline.rawValue, forKey: UserDefaultsKeys.viewModeRaw)
        for key in SettingsMigrationPolicy.deprecatedPreferenceKeys {
            defaults.set("legacy", forKey: key)
        }

        let settings = UserSettings(defaults: defaults)

        #expect(settings.appViewMode == .timeline)
        for key in SettingsMigrationPolicy.deprecatedPreferenceKeys {
            #expect(defaults.object(forKey: key) == nil)
        }
    }
}
