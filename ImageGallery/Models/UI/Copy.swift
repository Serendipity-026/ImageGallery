//
//  Copy.swift
//  ImageGallery
//
//  V5.50-2 + V5.50-3 + V5.50-4: 微文案字典 (microcopy dictionary)——所有用户可见字符串统一来源
//
//  4 条原则 (V5.44 设计):
//    1. 动词开头 + 主语宾语明确
//    2. 3 段式错误
//    3. 数字带量词
//    4. 空态带引导
//
//  未来 i18n 时直接换成 NSLocalizedString (V5.52 String Catalog 准备)
//

import Foundation

/// V5.50-2 + V5.50-3 + V5.50-4: 微文案字典——所有用户可见字符串统一来源
enum Copy {
}

// V6.163 (C21 follow-up): import location 失效原因 — GalleryError.importLocationUnavailable(reason:) 参数
//   跟 SecurityScopedBookmarkError 4 case 一一对应, 加上 settings 字段不存在的情况 (.missing)
//   caller 1 行 `present(GalleryError.importLocationUnavailable(reason: .stale))` 自动 persistent banner
enum ImportLocationIssue: String, Equatable {
    case missing       // settings.importLocationBookmark == nil + settings.defaultImportLocation == nil
    case stale         // SecurityScopedBookmarkError.stale — bookmark 还能 resolve 但 URL 已变
    case permissionDenied  // SecurityScopedBookmarkError.noPermission — TCC 拒绝
    case invalidData   // SecurityScopedBookmarkError.invalidData — bookmark data 损坏
    case unknown       // SecurityScopedBookmarkError.unknown — 兜底
}
