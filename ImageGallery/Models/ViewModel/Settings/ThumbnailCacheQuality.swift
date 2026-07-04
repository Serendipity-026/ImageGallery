//
//  ThumbnailCacheQuality.swift
//  ImageGallery
//
//  V6.299: 缩略图缓存质量 enum
//   3 档: low / medium / high
//   rawValue Int 存 UserDefaults (跟 TrashRetentionDays / ThumbnailLayoutMode 范式一致)
//
//  关联字段:
//   - UserSettings.thumbnailCacheQuality (V6.299 字段)
//   - UserDefaultsKeys.thumbnailCacheQuality (V6.299 key)
//   - SettingsView+Thumbnail.swift (V6.301 Picker)
//
//  V6.178.6 范式: enum case 加 @unknown default 兜底 (enum-completeness-scan 守护)
//

import Foundation

enum ThumbnailCacheQuality: Int, CaseIterable, Identifiable, Hashable {
    case low = 0      // 256pt 边, ~5x5 屏幕倍率, 节省磁盘
    case medium = 1   // 512pt 边, 默认, 平衡
    case high = 2     // 1024pt 边, 适合 Retina 大屏

    var id: Int { rawValue }

    /// V6.299: 默认 medium — 平衡 (跟 macOS Photos 真版一致)
    static let defaultValue: ThumbnailCacheQuality = .medium

    var displayName: String {
        switch self {
        case .low:    return Copy.settingsThumbnailCacheQualityLow
        case .medium: return Copy.settingsThumbnailCacheQualityMedium
        case .high:   return Copy.settingsThumbnailCacheQualityHigh
        // V6.178.6 范式: @unknown default 兜底
        @unknown default: return Copy.settingsThumbnailCacheQualityMedium
        }
    }

    /// V6.299: 缓存像素边长 (pt) — PhotoStorage / ThumbnailLoader 用
    var pixelSize: Int {
        switch self {
        case .low:    return 256
        case .medium: return 512
        case .high:   return 1024
        @unknown default: return 512
        }
    }
}
