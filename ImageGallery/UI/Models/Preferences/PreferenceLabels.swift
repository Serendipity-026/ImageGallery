@MainActor
extension DefaultTimeSource {
    var displayName: String {
        switch self {
        case .exif:       return Copy.Settings.settingsImportTimeSourceEXIF
        case .createdAt:  return Copy.Settings.settingsImportTimeSourceCreatedAt
        case .importedAt: return Copy.Settings.settingsImportTimeSourceImportedAt
        // @unknown default 兜底。
        @unknown default: return Copy.Settings.settingsImportTimeSourceEXIF
        }
    }

    var icon: String {
        switch self {
        case .exif:       return "camera.aperture"
        case .createdAt:  return "doc.badge.clock"
        case .importedAt: return "tray.and.arrow.down"
        @unknown default: return "camera.aperture"
        }
    }
}

@MainActor
extension ThumbnailCacheQuality {
    var displayName: String {
        switch self {
        case .low:    return Copy.Settings.settingsThumbnailCacheQualityLow
        case .medium: return Copy.Settings.settingsThumbnailCacheQualityMedium
        case .high:   return Copy.Settings.settingsThumbnailCacheQualityHigh
        // @unknown default 兜底。
        @unknown default: return Copy.Settings.settingsThumbnailCacheQualityMedium
        }
    }
}
