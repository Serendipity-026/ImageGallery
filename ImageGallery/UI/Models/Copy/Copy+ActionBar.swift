//
//  Copy+ActionBar.swift
//  ImageGallery
//
//  V6.148.1: 抽 Copy V6.37.5 ActionBar (选中操作条 + Toast + 上下文菜单) 段 → Copy+ActionBar.swift
//    V6.37.5: 选中操作条 + Toast + 上下文菜单 (16 行, 跟 ActiveFiltersBar / ToastView / CellContextMenuModifier 配对)
//      - ToastView: toastUndoHelp / toastCloseHelp (2 let, 撤销 + 关闭 .help tooltip, 含 ⌘Z glyph)
//      - CellContextMenuModifier: contextMenuRotateLeft/Right/Submenu/ViewSubmenu/Edit/Share (6 let, 3 tier 分组 + 旋转 submenu)
//    V6.71 (取消 ContextualSelectionBar): 删 11 个 miniToolbar* key — ContextualSelectionBar.swift 已删
//    复用 Copy.tagLabel / Copy.delete / Copy.selectedCount / Copy.sidebarUnfiled / Copy.create (不变, 在其他 file)
//    之前在 Copy+Workflow.swift (跟 V6.37.5-8 4 MARK 段 同 file, V6.146.4 抽走 V6.37.5-9 后 V6.147.3 又抽走 V6.37.9 5 子段, 剩 V6.37.5-8 4 MARK)
//    抽出理由: ActionBar (选中操作条 + Toast + 上下文菜单) 独立 — 跟 Filter (V6.148.2) + Grid+Empty (V6.148.3) 主题归类
//    范式: enum Copy extension (跟 V6.147 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.toastUndoHelp / Copy.contextMenuXxx 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - ToastView (Views) — toastUndoHelp / toastCloseHelp 配对
//    - CellContextMenuModifier (Views/Detail) — contextMenuXxx 配对
//

import Foundation

extension Copy {
    // MARK: - V6.37.5: 选中操作条 + Toast + 上下文菜单
    // V6.71 (取消 ContextualSelectionBar): 删 11 个 miniToolbar* key — ContextualSelectionBar.swift 已删
    //   复用 Copy.tagLabel / Copy.delete / Copy.selectedCount / Copy.sidebarUnfiled / Copy.create (不变)
    //   Copy.more 保留 (跟 contextual 无关, 是通用 label)
    // ToastView — undo/close .help (含 ⌘Z glyph)
    //   注: 复用 Copy.undo ("撤销") 给主 Text, .help 单独走新 key 保留快捷键 glyph
    static let toastUndoHelp = String(localized: "toastUndoHelp", defaultValue: "撤销 (⌘Z)")
    static let toastCloseHelp = String(localized: "toastCloseHelp", defaultValue: "关闭")
    // CellContextMenuModifier — 3 tier 分组 (视图 / 编辑 / 分享) + 旋转 submenu
    static let contextMenuRotateLeft = String(localized: "contextMenuRotateLeft", defaultValue: "向左旋转")
    static let contextMenuRotateRight = String(localized: "contextMenuRotateRight", defaultValue: "向右旋转")
    static let contextMenuRotateSubmenu = String(localized: "contextMenuRotateSubmenu", defaultValue: "旋转")
    static let contextMenuViewSubmenu = String(localized: "contextMenuViewSubmenu", defaultValue: "视图")
    static let contextMenuEdit = String(localized: "contextMenuEdit", defaultValue: "编辑")
    static let contextMenuShare = String(localized: "contextMenuShare", defaultValue: "分享")

}
