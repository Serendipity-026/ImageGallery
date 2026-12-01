//
//  ThumbnailCacheQuality.swift
//  ImageGallery
//
//  缩略图缓存质量 enum。
//  rawValue Int 存 UserDefaults。
//
//  关联字段:
//   - UserSettings.thumbnailCacheQuality
//   - UserDefaultsKeys.thumbnailCacheQuality
//   - SettingsView+Thumbnail.swift
//

import Foundation

enum ThumbnailCacheQuality: Int, CaseIterable, Identifiable, Hashable {
    case low = 0      // 256pt 边, ~5x5 屏幕倍率, 节省磁盘
    case medium = 1   // 512pt 边, 默认, 平衡
    case high = 2     // 1024pt 边, 适合 Retina 大屏

    var id: Int { rawValue }

    /// 默认 medium，平衡清晰度和磁盘占用。
    static let defaultValue: ThumbnailCacheQuality = .medium

    var displayName: String {
        switch self {
        case .low:    return Copy.settingsThumbnailCacheQualityLow
        case .medium: return Copy.settingsThumbnailCacheQualityMedium
        case .high:   return Copy.settingsThumbnailCacheQualityHigh
        // @unknown default 兜底。
        @unknown default: return Copy.settingsThumbnailCacheQualityMedium
        }
    }

    /// 缓存像素边长 (pt)，PhotoStorage / ThumbnailLoader 使用。
    var pixelSize: Int {
        switch self {
        case .low:    return Int(ThumbnailPixelTiers.small)
        case .medium: return Int(ThumbnailPixelTiers.medium)
        case .high:   return Int(ThumbnailPixelTiers.large)
        @unknown default: return Int(ThumbnailPixelTiers.medium)
        }
    }
}
