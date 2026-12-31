//
//  Copy.swift
//  ImageGallery
//
//  Microcopy dictionary for user-facing strings.
//
//  Copywriting principles:
//    1. 动词开头 + 主语宾语明确
//    2. 3 段式错误
//    3. 数字带量词
//    4. 空态带引导
//

import Foundation

/// Microcopy dictionary for user-facing strings.
enum Copy {
}

// Import location failure reason for GalleryError.importLocationUnavailable(reason:).
enum ImportLocationIssue: String, Equatable {
    case missing       // settings.importLocationBookmark == nil + settings.defaultImportLocation == nil
    case stale         // SecurityScopedBookmarkError.stale — bookmark 还能 resolve 但 URL 已变
    case permissionDenied  // SecurityScopedBookmarkError.noPermission — TCC 拒绝
    case invalidData   // SecurityScopedBookmarkError.invalidData — bookmark data 损坏
    case unknown       // SecurityScopedBookmarkError.unknown — 兜底
}
