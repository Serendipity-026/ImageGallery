//
//  ExportFormat.swift
//  ImageGallery
//
//  V5.90 NEW: 导出图片格式 enum——UserSettings.defaultExportFormat 镜像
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

    /// V5.90: 默认 jpg——兼容性最好 (所有系统/应用/浏览器)
    static let defaultValue: ExportFormat = .jpg

    var displayName: String {
        switch self {
        case .jpg:  return "JPG"
        case .png:  return "PNG"
        case .heic: return "HEIC"
        // V6.178.7: @unknown default 兜底 — jpg (跟 defaultValue 一致, 兼容性最好)
        @unknown default: return "JPG"
        }
    }

    // V6.95.51 (P3 清理): 删 fileExtension — 0 reader
    //   之前 V5.90 加, 跟 displayName 一起供 export 文件名拼接
    //   实际 V6.95.x 改用 URL 文件扩展 (.pathExtension) 直接读, 不再调 .fileExtension
}
