//
//  DefaultTimeSource.swift
//  ImageGallery
//
//  V6.299: 导入时默认时间来源 enum
//   3 选项: exif (EXIF DateTimeOriginal) / createdAt (文件创建时间) / importedAt (导入时间)
//   rawValue String 存 UserDefaults (跟 DoubleClickAction / SortOption 范式一致)
//
//  关联字段:
//   - UserSettings.defaultTimeSource (V6.299 字段)
//   - UserDefaultsKeys.defaultTimeSource (V6.299 key)
//   - SettingsView+Import.swift (V6.302 Picker)
//
//  V6.178.6 范式: enum case 加 @unknown default 兜底 (enum-completeness-scan 守护)
//

import Foundation

enum DefaultTimeSource: String, CaseIterable, Identifiable, Hashable {
    case exif        // EXIF 拍摄时间 (DateTimeOriginal)
    case createdAt   // 文件创建时间 (文件系统 mtime/ctime)
    case importedAt  // 导入时间 (本次导入时刻)

    var id: String { rawValue }

    /// V6.299: 默认 exif — 跟 macOS Photos 真版一致, 拍摄时间最准确
    static let defaultValue: DefaultTimeSource = .exif

    var displayName: String {
        switch self {
        case .exif:       return Copy.settingsImportTimeSourceEXIF
        case .createdAt:  return Copy.settingsImportTimeSourceCreatedAt
        case .importedAt: return Copy.settingsImportTimeSourceImportedAt
        // V6.178.6 范式: @unknown default 兜底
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
