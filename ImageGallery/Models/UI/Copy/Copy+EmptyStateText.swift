//
//  Copy+EmptyStateText.swift
//  ImageGallery
//
//  V6.145.2: 抽 Copy 空态 (含引导) 段 → Copy+EmptyStateText.swift
//    空态 (含引导: emptyLibrary / emptyRecycleBin / selectAPhoto / selectPhotosHint / 5+ let)
//    命名说明: 加 Text 后缀区分 EmptyStateView (Views/Detail/EmptyStateView.swift) — 本 file 是 Copy 字面量, 不是 View
//    之前在 Copy+Core.swift (跟 14 个 MARK 段同 file, V6.41 起点, V6.145.1 抽走 Action 段)
//    抽出理由: 空态文案独立 — 跟 Action (V6.145.1) + Detail/StatusBar/Settings (V6.145.3) + Sidebar (V6.145.4) + Filter/Drop/Confirm/Dup/ContextMenu/Count (V6.145.5) 主题归类
//    范式: enum Copy extension (跟 V6.145.1 Copy+Action 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.emptyLibrary / Copy.selectAPhoto 等直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - EmptyStateView / PhotoGridEmptyState (Views/Detail) — emptyXxx / selectAPhoto 调用方
//    - SidebarView — emptyNoTags 配对 (V6.145.4 抽走 Sidebar 段后会重复一次, 跟 V6.14.3 sidebarSectionXxx 区分)
//

import Foundation

extension Copy {
    // MARK: - 空态 (含引导)
    static let emptyLibrary = String(localized: "emptyLibrary", defaultValue: "图库还是空的")
    static let emptyLibraryHint = String(localized: "emptyLibraryHint", defaultValue: "把图片拖到这里，或点击 ⌘O 导入")
    static let emptyRecycleBin = String(localized: "emptyRecycleBin", defaultValue: "回收站是空的")
    static let selectAPhoto = String(localized: "selectAPhoto", defaultValue: "选择一张图片")
    static let selectAPhotoHint = String(localized: "selectAPhotoHint", defaultValue: "← → 切换 · ⌘+点击 多选 · ⌥+拖动 框选")
    static let thumbnailLoadFailed = String(localized: "thumbnailLoadFailed", defaultValue: "加载失败")
    // V6.95.16 (V-5 T6): 失败态重试文案 + tooltip
    //   "重新加载" 表达"可点击重试", Photos 真版范式
    static let thumbnailRetry = String(localized: "thumbnailRetry", defaultValue: "重新加载")
    // V6.95.16: 失败态 hover tooltip — 解释重试动作
    static let thumbnailRetryHelp = String(localized: "thumbnailRetryHelp", defaultValue: "点击重新加载此图片")
}
