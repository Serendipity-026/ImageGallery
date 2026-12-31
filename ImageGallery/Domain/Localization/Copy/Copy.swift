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
//  The dictionary is grouped into nested namespaces by product area so no
//  single type carries the full catalogue. Each namespace's members live in
//  `extension Copy.<Area>` declarations in the matching Copy+*.swift files
//  (top-level files for single-area namespaces, subdirectories for groups):
//
//    Copy.AI            Copy+AI.swift
//    Copy.Accessibility Copy+Accessibility.swift
//    Copy.Action        Copy+Action.swift
//    Copy.Batch         Copy+Batch.swift
//    Copy.Detail        Copy+Detail.swift
//    Copy.LocalVision   Copy+LocalVision.swift
//    Copy.Models        Copy+Models.swift
//    Copy.Panel         Copy+Panel.swift
//    Copy.Settings      Copy+Settings.swift
//    Copy.Feedback      Feedback/*.swift
//    Copy.Import        Import/*.swift
//    Copy.Library       Library/*.swift
//    Copy.Navigation    Navigation/*.swift
//

import Foundation

/// Microcopy dictionary for user-facing strings.
enum Copy {
    /// AI 与模型状态文案（Copy+AI.swift）。
    enum AI {}
    /// 辅助功能标签与标注工具文案（Copy+Accessibility.swift）。
    enum Accessibility {}
    /// 动作结果与错误文案（Copy+Action.swift）。
    enum Action {}
    /// 批量操作后的撤销与 Toast 文案（Copy+Batch.swift）。
    enum Batch {}
    /// 查看器详情、文档状态与撤销文案（Copy+Detail.swift）。
    enum Detail {}
    /// 本地视觉分析的界面文案（Copy+LocalVision.swift）。
    enum LocalVision {}
    /// 模型枚举与设置选项的展示名（Copy+Models.swift）。
    enum Models {}
    /// 面板、检查器与计数文案（Copy+Panel.swift）。
    enum Panel {}
    /// 设置页分组、开关与说明文案（Copy+Settings.swift）。
    enum Settings {}
    /// 空态、反馈、库健康检查、存储与操作提示（Feedback/）。
    enum Feedback {}
    /// 导入、浏览器扩展与网页导入（Import/）。
    enum Import {}
    /// 图库浏览、专辑、标签、筛选与重复项（Library/）。
    enum Library {}
    /// 侧栏、菜单、工具栏与上下文菜单（Navigation/）。
    enum Navigation {}
}

// Import location failure reason for GalleryError.importLocationUnavailable(reason:).
enum ImportLocationIssue: String, Equatable {
    case missing       // settings.importLocationBookmark == nil + settings.defaultImportLocation == nil
    case stale         // SecurityScopedBookmarkError.stale — bookmark 还能 resolve 但 URL 已变
    case permissionDenied  // SecurityScopedBookmarkError.noPermission — TCC 拒绝
    case invalidData   // SecurityScopedBookmarkError.invalidData — bookmark data 损坏
    case unknown       // SecurityScopedBookmarkError.unknown — 兜底
}
