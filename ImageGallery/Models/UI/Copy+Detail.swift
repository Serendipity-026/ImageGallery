//
//  Copy+Detail.swift
//  ImageGallery
//
//  V6.146.1: 抽 Copy 详情面板 段 → Copy+Detail.swift
//    V6.37.2: 详情面板 (DetailView 配对, 19 行)
//      - detailPrevHelp / detailNextHelp (导航 .help tooltip)
//      - detailLoadFailed / detailShowInFinder (大图错误态 caption + '在 Finder 中显示' button)
//      - undoRemoveTag / undoRename / undoAddTag (3 func, DetailView undo description 插值)
//    之前在 Copy+Settings.swift (跟 8 个 MARK 段同 file, 名字误导 — 实际是"非 Settings 微文案集中段")
//    抽出理由: 详情面板 1 段独立成 file — 跟 Settings 真正段 (V6.146.2) + 侧栏 (V6.146.3) + 选中操作条/Toast/筛选/网格/空态/收尾 (V6.146.4) 主题归类
//    范式: enum Copy extension (跟 V6.144-145 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.detailXxx / Copy.undoXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - DetailView (Views/Detail) — detailPrevHelp / detailNextHelp / detailLoadFailed / detailShowInFinder / undoXxx 配对
//

import Foundation

extension Copy {
    // MARK: - V6.37.2: 详情面板
    // DetailView 顶部导航按钮 .help tooltip
    static let detailPrevHelp = String(localized: "detailPrevHelp", defaultValue: "上一张 (←)")
    static let detailNextHelp = String(localized: "detailNextHelp", defaultValue: "下一张 (→)")
    // V6.54 (design polish): DetailView bigImageCard 错误态
    //   之前只显示 SF Symbol triangle — 用户看不出原因
    //   现在: caption + '在 Finder 中显示' button (跳转 photo.fileURL.dirname)
    static let detailLoadFailed = String(localized: "detailLoadFailed", defaultValue: "无法读取文件, 可能已被移动或删除")
    static let detailShowInFinder = String(localized: "detailShowInFinder", defaultValue: "在 Finder 中显示")
    // DetailView undo description (含 tag.name / filename 插值, %@)
    static func undoRemoveTag(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoRemoveTag", defaultValue: "移除标签 %@"), tagName)
    }
    static func undoRename(_ filename: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoRename", defaultValue: "重命名为 %@"), filename)
    }
    static func undoAddTag(_ tagName: String) -> String {
        String.localizedStringWithFormat(String(localized: "undoAddTag", defaultValue: "添加标签 %@"), tagName)
    }

}
