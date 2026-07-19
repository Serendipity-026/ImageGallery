//
//  SettingsMigrationPolicy.swift
//  ImageGallery
//
//  One-way normalization for preferences written by releases before the
//  Photos-native settings contract was consolidated.
//

import Foundation

enum SettingsMigrationPolicy {
    /// Removed controls must not leave active-looking state behind. Keep the
    /// key spellings centralized until a later release no longer needs to
    /// recognize these historical values.
    static let deprecatedPreferenceKeys: [String] = [
        UserDefaultsKeys.thumbnailLayoutMode,
        UserDefaultsKeys.asyncThumbnailCache,
        UserDefaultsKeys.autoDeduplicate,
        UserDefaultsKeys.autoGenerateThumbnails,
        UserDefaultsKeys.readEXIF,
        UserDefaultsKeys.defaultTimeSource,
        UserDefaultsKeys.copyOnImport,
        UserDefaultsKeys.keepOriginalPath,
        UserDefaultsKeys.detectMissingFiles,
        UserDefaultsKeys.deprecatedDoubleClickAction,
    ]

    static func normalizedThumbnailSize(_ storedValue: Double) -> Double {
        ThumbnailSizingPolicy.clamp(storedValue)
    }

    static func removeDeprecatedPreferences(from defaults: UserDefaults) {
        for key in deprecatedPreferenceKeys {
            defaults.removeObject(forKey: key)
        }
    }
}
