@MainActor
extension DefaultTimeSource {
    var displayName: String {
        switch self {
        case .exif:       return Copy.settingsImportTimeSourceEXIF
        case .createdAt:  return Copy.settingsImportTimeSourceCreatedAt
        case .importedAt: return Copy.settingsImportTimeSourceImportedAt
        // @unknown default 兜底。
        @unknown default: return Copy.settingsImportTimeSourceEXIF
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
        case .low:    return Copy.settingsThumbnailCacheQualityLow
        case .medium: return Copy.settingsThumbnailCacheQualityMedium
        case .high:   return Copy.settingsThumbnailCacheQualityHigh
        // @unknown default 兜底。
        @unknown default: return Copy.settingsThumbnailCacheQualityMedium
        }
    }
}
