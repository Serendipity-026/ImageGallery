//
//  DefaultTimeSource.swift
//  ImageGallery
//
//  导入时默认时间来源 enum。
//  rawValue String 存 UserDefaults。
//
//  关联字段:
//   - UserSettings.defaultTimeSource
//   - UserDefaultsKeys.defaultTimeSource
//   - LibrarySettingsView
//

import Foundation

enum DefaultTimeSource: String, CaseIterable, Identifiable, Hashable {
    case exif        // EXIF 拍摄时间 (DateTimeOriginal)
    case createdAt   // 文件创建时间 (文件系统 mtime/ctime)
    case importedAt  // 导入时间 (本次导入时刻)

    var id: String { rawValue }

    /// 默认 exif，优先使用拍摄时间。
    static let defaultValue: DefaultTimeSource = .exif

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
