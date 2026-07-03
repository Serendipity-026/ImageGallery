//
//  Copy+Panel.swift
//  ImageGallery
//
//  V6.145.3: 抽 Copy 详情面板 + 状态栏 + 设置面板 段 → Copy+Panel.swift
//    详情面板: photoPosition / photoPosition1Indexed / thumbnailSizeLabel (3 func, 跟 DetailView 配对)
//    状态栏: statusBarXxx 6 let (selectedCount / totalCount / fileSize)
//    设置面板: settingsXxx 3 let + 1 func (viewModeGrid/List/Timeline + recycleBinSubtitle, 跟 SettingsView 配对)
//    之前在 Copy+Core.swift (跟 14 个 MARK 段同 file, V6.41 起点, V6.145.1-2 抽走 Action + EmptyState)
//    抽出理由: 详情/状态栏/设置都是"面板级 UI" — 跟 Action (V6.145.1) + EmptyState (V6.145.2) + Sidebar (V6.145.4) + Filter/Drop/Confirm/Dup/ContextMenu/Count (V6.145.5) 主题归类
//    范式: enum Copy extension (跟 V6.145.1-2 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.photoPosition / Copy.statusBarXxx / Copy.settingsXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - DetailView (Views/Detail) — photoPosition / thumbnailSizeLabel 配对
//    - StatusBar (Views/Layout) — statusBarXxx 配对
//    - SettingsView (Views/Settings) — settingsXxx / viewModeXxx 配对
//

import Foundation

extension Copy {
    // MARK: - 详情面板
    static func photoPosition(current: Int, total: Int) -> String { String.localizedStringWithFormat(String(localized: "photoPosition", defaultValue: "%lld / %lld"), current, total) }
    static func photoPosition1Indexed(current: Int, total: Int) -> String { String.localizedStringWithFormat(String(localized: "photoPosition1Indexed", defaultValue: "%lld / %lld"), current, total) }
    static func imageDimensions(width: Int, height: Int) -> String { String.localizedStringWithFormat(String(localized: "imageDimensions", defaultValue: "%lld × %lld"), width, height) }
    static let renameHint = String(localized: "renameHint", defaultValue: "给图片一个新名字（不包含扩展名）")
    static let tagLabel = String(localized: "tagLabel", defaultValue: "标签")
    static let addTagHint = String(localized: "addTagHint", defaultValue: "点击 + 添加标签")
    static let deletePhotoConfirm = String(localized: "deletePhotoConfirm", defaultValue: "图片将从图库中移除，文件也会被永久删除。")
    static let emptyRecycleBinConfirm = String(localized: "emptyRecycleBinConfirm", defaultValue: "回收站里的所有照片将被永久删除，无法恢复。")
    // V6.09: confirmationDialog title 入库——之前 ContentView+BatchDialogs:58 hardcoded
    static let emptyRecycleBinConfirmTitle = String(localized: "emptyRecycleBinConfirmTitle", defaultValue: "确定要清空回收站吗？")
    static func recycleBinCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "recycleBinCount", defaultValue: "回收站有 %lld 张"), count) }

    // MARK: - 状态栏
    static func totalCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "totalCount", defaultValue: "%lld 张"), count) }
    static func selectedCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "selectedCount", defaultValue: "已选 %lld 张"), count) }
    static let statusSeparator = String(localized: "statusSeparator", defaultValue: "·")
    static func daysRemaining(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "daysRemaining", defaultValue: "%lld"), days) }

    // MARK: - 设置面板
    static let viewModeGrid = String(localized: "viewModeGrid", defaultValue: "网格")
    static let viewModeList = String(localized: "viewModeList", defaultValue: "列表")
    static let viewModeTimeline = String(localized: "viewModeTimeline", defaultValue: "时间线")
    static let recycleBinSubtitle = String(localized: "recycleBinSubtitle", defaultValue: "删除的图片会先进入回收站，超过下面设置的天数后会被自动永久删除。")
    static func thumbnailSizeLabel(_ size: Int) -> String { String.localizedStringWithFormat(String(localized: "thumbnailSizeLabel", defaultValue: "%lld"), size) }
}
