//
//  Copy+SidebarText.swift
//  ImageGallery
//
//  V6.146.3: 抽 Copy 侧栏 + 智能文件夹 段 → Copy+SidebarText.swift
//    V6.37.4: 侧栏 + 智能文件夹 (37 行, 跟 SidebarView 配对)
//      - SidebarRow a11y label (sidebarRowShowLabel / sidebarRowHideLabel 2 func, 含 %@ 插值)
//      - sidebarUnfiled (未整理 sidebar row label)
//      - smartFolderXxx 30+ let (smart folder name / icon / filter section / empty hint / fallback)
//    命名说明: 加 Text 后缀区分 Copy+Sidebar (V6.145.4 抽的"侧栏/按钮 + V6.14.3 侧栏 i18n 段" 38 let) — 本 file 是"侧栏 a11y + 智能文件夹" 微文案
//    之前在 Copy+Settings.swift (跟 8 个 MARK 段同 file, V6.146.1-2 抽走 Detail + SettingsPage)
//    抽出理由: 侧栏 a11y + 智能文件夹都是"侧栏导航层" — 跟 Detail (V6.146.1) + SettingsPage (V6.146.2) + 选中操作条/Toast/筛选/网格/空态/收尾 (V6.146.4) 主题归类
//    范式: enum Copy extension (跟 V6.146.1-2 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.sidebarRowXxx / Copy.sidebarUnfiled / Copy.smartFolderXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - SidebarView (Views/Layout/SidebarView.swift) — sidebarRowXxx / sidebarUnfiled 配对
//    - SmartFolderView (Views) — smartFolderXxx 配对
//    - 跟 Copy+Sidebar (V6.145.4 抽的"侧栏/按钮 + V6.14.3 侧栏 i18n 段") 区分: 本 file 偏 a11y + 智能文件夹
//

import Foundation

extension Copy {
    // MARK: - V6.37.4: 侧栏 + 智能文件夹
    // SidebarRow — a11y label (含 %@)
    static func sidebarRowShowLabel(_ name: String) -> String {
        String.localizedStringWithFormat(String(localized: "sidebarRowShowLabel", defaultValue: "显示 %@"), name)
    }
    // SidebarView — 智能文件夹 section 菜单 + 列表项
    static let sidebarNewSmartFolder = String(localized: "sidebarNewSmartFolder", defaultValue: "新建智能文件夹")
    static let sidebarCollapse = String(localized: "sidebarCollapse", defaultValue: "折叠")
    static let sidebarExpand = String(localized: "sidebarExpand", defaultValue: "展开")
    static let sidebarDeleteSmartFolder = String(localized: "sidebarDeleteSmartFolder", defaultValue: "删除智能文件夹")
    // SmartFolderCreateSheet — 4 维 filter 摘要 (含 %lld)
    static func smartFolderFolderCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderFolderCount", defaultValue: "%lld 文件夹"), count)
    }
    static func smartFolderTagCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderTagCount", defaultValue: "%lld 标签"), count)
    }
    static func smartFolderShapeCount(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderShapeCount", defaultValue: "%lld 形状"), count)
    }
    static func smartFolderMinRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "smartFolderMinRating", defaultValue: "≥%lld 星"), rating)
    }
    // SmartFolder enum — 13 个 icon displayName
    static let smartFolderIconStar = String(localized: "smartFolderIconStar", defaultValue: "星标")
    static let smartFolderIconHeart = String(localized: "smartFolderIconHeart", defaultValue: "喜欢")
    static let smartFolderIconFlame = String(localized: "smartFolderIconFlame", defaultValue: "热门")
    static let smartFolderIconLeaf = String(localized: "smartFolderIconLeaf", defaultValue: "自然")
    static let smartFolderIconStarCircle = String(localized: "smartFolderIconStarCircle", defaultValue: "精选")
    static let smartFolderIconHeartCircle = String(localized: "smartFolderIconHeartCircle", defaultValue: "收藏")
    static let smartFolderIconBookmark = String(localized: "smartFolderIconBookmark", defaultValue: "书签")
    static let smartFolderIconTag = String(localized: "smartFolderIconTag", defaultValue: "标签")
    static let smartFolderIconFolder = String(localized: "smartFolderIconFolder", defaultValue: "文件夹")
    static let smartFolderIconPhotoStack = String(localized: "smartFolderIconPhotoStack", defaultValue: "相册")
    static let smartFolderIconSun = String(localized: "smartFolderIconSun", defaultValue: "明亮")
    static let smartFolderIconMoon = String(localized: "smartFolderIconMoon", defaultValue: "夜景")
    static let smartFolderIconSparkle = String(localized: "smartFolderIconSparkle", defaultValue: "精选集")
}
