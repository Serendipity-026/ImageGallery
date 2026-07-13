//
//  ExportFormat.swift
//  ImageGallery
//
//  Export image format options mirrored by UserSettings.defaultExportFormat.
//    3 选项: jpg (兼容性最好) / png (无损, 大文件) / heic (高效压缩, Apple 生态)
//
//  镜像模式同 SortOption / ThumbnailLayoutMode——rawValue 是 String 存 UserDefaults
//

import Foundation

enum ExportFormat: String, CaseIterable, Identifiable, Hashable {
    case jpg
    case png
    case heic

    var id: String { rawValue }

    /// 默认 jpg: 兼容性最好。
    static let defaultValue: ExportFormat = .jpg

    var displayName: String {
        switch self {
        case .jpg:  return "JPG"
        case .png:  return "PNG"
        case .heic: return "HEIC"
        // Unknown future values fall back to the default format.
        @unknown default: return "JPG"
        }
    }

}
