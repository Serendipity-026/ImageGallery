//
//  Copy+Sidebar.swift
//  ImageGallery
//
//  V6.145.4: 抽 Copy 侧栏 / 按钮 + V6.14.3 侧栏 label i18n 段 → Copy+Sidebar.swift
//    侧栏 / 按钮: newFolder / newSmartFolder / addTag / newTag / emptyNoTags / emptyNoTagsHint / emptyNoSmartFolder (7 let, 跟 SidebarView 配对)
//    V6.14.3 侧栏 label i18n 化: sidebarSectionFolders / sidebarSectionAlbums / sidebarSectionSmartFolders / sidebarSectionTags / sidebarSectionTagsHint / etc (8 let, 之前 SidebarView 12 个 hardcoded 中文 → xcstrings)
//    之前在 Copy+Core.swift (跟 14 个 MARK 段同 file, V6.41 起点, V6.145.1-3 抽走 Action + EmptyState + Panel)
//    抽出理由: 侧栏 2 段都是"侧栏 label" — 跟 Action (V6.145.1) + EmptyState (V6.145.2) + Panel (V6.145.3) + Filter/Drop/Confirm/Dup/ContextMenu/Count (V6.145.5) 主题归类
//    范式: enum Copy extension (跟 V6.145.1-3 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.newFolder / Copy.sidebarSectionXxx 等直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - SidebarView (Views/Layout/SidebarView.swift) — newFolder / newSmartFolder / sidebarSectionXxx 配对
//    - SidebarView 12 个 hardcoded 段 (V6.14.3 起点) — sidebarSectionXxx
//

import Foundation

extension Copy {
    // MARK: - 侧栏 / 按钮
    static let newFolder = String(localized: "newFolder", defaultValue: "新建文件夹")
    static let newTag = String(localized: "newTag", defaultValue: "新建标签")
    static let folderNamePlaceholder = String(localized: "folderNamePlaceholder", defaultValue: "文件夹名称")
    static let cancel = String(localized: "cancel", defaultValue: "取消")
    static let create = String(localized: "create", defaultValue: "创建")
    static let confirm = String(localized: "confirm", defaultValue: "确定")
    static let delete = String(localized: "delete", defaultValue: "删除")

    // MARK: - V6.14.3: 侧栏 label i18n 化
    //   之前 SidebarView 12 个 hardcoded 中文 ("全部"/"待整理"/"重复图"/"最近 7 天" 等)
    //   走 String(localized:defaultValue:) xcstrings 模式
    //   未来 zh-Hant 真翻译 (V6.15) 只需 xcstrings 加翻译, 代码不动
    // 智能文件夹 row label
    static let sidebarAll = String(localized: "sidebarAll", defaultValue: "全部")
    static let sidebarUnfiled = String(localized: "sidebarUnfiled", defaultValue: "待整理")
    static let sidebarDuplicates = String(localized: "sidebarDuplicates", defaultValue: "重复图")
    static let sidebarRecent7Days = String(localized: "sidebarRecent7Days", defaultValue: "最近 7 天")
    static let sidebarLargeFiles = String(localized: "sidebarLargeFiles", defaultValue: "大图（>5MB）")
    static let sidebarRecentlyDeleted = String(localized: "sidebarRecentlyDeleted", defaultValue: "回收站")
    // section header
    // 2026-06-29 (B1-B6 改造 V6.95.50): sidebar 段重命名
    //   "我的图馆" → "图库" (跟 Photos 真版一致)
    //   "我的文件夹" → "相簿" (跟 Photos 真版一致)
    //   新增 "更多项目" 段 (收纳: 待整理/重复图/最近7天/大图/最近删除)
    // V6.95.50: 删 sidebarSectionLibrary "图库" — B1-B6 改造后 0 引用
    //   SidebarView 5 段 → 3 段扁平化 (图馆 + 智能文件夹 + 我的文件夹 + 标签 → 图馆 + 智能文件夹 + 相簿)
    //   "图库" 段名跟我的图馆 (我的图馆/我的图片) 视觉撞名, 整段已删
    // V6.95.50: 新增 "更多项目" 段 (Photos 真版范式)
    static let sidebarMoreItems = String(localized: "sidebarMoreItems", defaultValue: "更多项目")
    // V6.95.50: 新增 "相簿" 段 (智能文件夹 + 我的文件夹 合并段名)
    static let sidebarSectionAlbums = String(localized: "sidebarSectionAlbums", defaultValue: "相簿")
    // V6.23 (Bug fix): 智能文件夹独立 section — 之前跟"我的图馆"合并, "+" 在 Library header 语义错位
    //   Photos.app 范式: Smart Albums 独立 section, 跟 Library 平级; Folders/Tags 也是独立 section
    static let sidebarSectionSmartFolders = String(localized: "sidebarSectionSmartFolders", defaultValue: "智能文件夹")
    static let sidebarSectionFolders = String(localized: "sidebarSectionFolders", defaultValue: "我的文件夹")  // V6.95.50: 段名独立保留, 跟 sidebarSectionAlbums (相簿 段) 区分
    static let sidebarSectionTags = String(localized: "sidebarSectionTags", defaultValue: "标签")
    static let sidebarSectionRecycleBin = String(localized: "sidebarSectionRecycleBin", defaultValue: "最近删除")
    // 标签 section 空态
    static let emptyNoTags = String(localized: "emptyNoTags", defaultValue: "还没有标签")
    static let emptyNoTagsHint = String(localized: "emptyNoTagsHint", defaultValue: "新建一个标签，给照片打上分类标记")
}
