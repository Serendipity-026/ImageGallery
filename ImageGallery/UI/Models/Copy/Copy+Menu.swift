//
//  Copy+Menu.swift
//  ImageGallery
//
//  V6.144.2: 抽 Copy ViewMode + 应用菜单 + Confirm + 输入框 段 → Copy+Menu.swift
//    V5.50-4 扩展: 视图模式 (viewModeGrid/List/Timeline 3 let) + 应用菜单 (appMenu 5 let) + Confirm (confirmXxx 8 let) + 输入框 (textFieldXxx 7 let)
//    之前在 Copy+UI.swift (跟 a11y 段同 file, V6.144.1 抽走 a11y)
//    抽出理由: 4 个 V5.50-4 段都是"菜单/视图层 UI 文案" — 跟 a11y 标签 (V6.144.1) + 排序/View菜单/工具栏 (V6.144.3) + 上下文菜单 (V6.144.4) 主题归类
//    范式: enum Copy extension (跟 V6.144.1 Copy+Accessibility 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.viewModeXxx / Copy.appMenuXxx / Copy.confirmXxx / Copy.textFieldXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - View 菜单 / Confirm dialog / 输入框 placeholder 调用方
//

import Foundation

extension Copy {
    // MARK: - 视图模式 (V5.50-4 扩展——菜单用全名，区别于设置面板的 "网格" 简称)
    static let viewModeGridFull = String(localized: "viewModeGridFull", defaultValue: "缩略图视图")
    static let viewModeListFull = String(localized: "viewModeListFull", defaultValue: "列表视图")
    static let viewModeTimelineFull = String(localized: "viewModeTimelineFull", defaultValue: "时间线视图")

    // MARK: - 应用菜单 (V5.50-4 扩展)
    static let previousPhoto = String(localized: "previousPhoto", defaultValue: "上一张")
    static let nextPhoto = String(localized: "nextPhoto", defaultValue: "下一张")
    static let menuSearch = String(localized: "menuSearch", defaultValue: "搜索")
    static let menuNewAlbum = String(localized: "menuNewAlbum", defaultValue: "新建相簿")
    static let menuToggleInspector = String(localized: "menuToggleInspector", defaultValue: "显示/隐藏详情面板")
    static let clearMenu = String(localized: "clearMenu", defaultValue: "清空菜单")
    static let noRecentFiles = String(localized: "noRecentFiles", defaultValue: "无最近文件")
    static func recentFile(index: Int, filename: String) -> String { String.localizedStringWithFormat(String(localized: "recentFile", defaultValue: "%lld. %@"), index, filename) }

    // MARK: - Confirm 按钮 (V5.50-4 扩展)
    static let empty = String(localized: "empty", defaultValue: "清空")
    static let skipAll = String(localized: "skipAll", defaultValue: "全部跳过（保留现有）")
    static let importAll = String(localized: "importAll", defaultValue: "全部导入（可能重复）")
    static let deleteConfirmTitle = String(localized: "deleteConfirmTitle", defaultValue: "确定要删除这张图片吗？")
    // V6.09: alert title 入库——之前 DetailView:126 hardcoded
    static let renamePhotoTitle = String(localized: "renamePhotoTitle", defaultValue: "重命名")

    // MARK: - 输入框 (V5.50-4 扩展)
    static let tagNamePlaceholder = String(localized: "tagNamePlaceholder", defaultValue: "标签名称")
    // V6.11: DetailView:127 新文件名 placeholder 入库
    static let newFileNamePlaceholder = String(localized: "newFileNamePlaceholder", defaultValue: "新文件名")
    // V6.11: DetailView:395 .help 文案入库
    static let addTag = String(localized: "addTag", defaultValue: "添加标签")
}
