//
//  ContentView+Bindings.swift
//  ImageGallery
//
//  V6.124.1: 抽 Bindable 包装 + 重复 closure binding + 死代码清理到独立 file
//    - bindableModel / bindableGrid: V5.52-3 (macOS 14+ @Bindable shadow 模式)
//      V6.28 拆 bindableGrid (Bindable<GridViewModel>)
//    - showingDuplicateCheck: V4.0.0 抽 importDuplicateCheck 到 binding, V5.52-4 走 model
//    - 7 dead forwarder 注释 (V6.19.3 P0 #13 删 checkStorage/createFolderFromAlert 等
//      1-line forwarder 历史 — caller 走 model.X() 闭包)
//    - 6 dead helper 注释 (V5.7 toggleFavorite / V4.8.0 toolbarContent / V4.9.1 showViewOptions /
//      V6.74.2 syncTitlebarAccessory / V5.39.7 onReorder no-op 等)
//    - 死代码 L225-230 (V6.19.3 P0 #13 删 forwarder 后残留 6 行注释)
//    跟 V6.123.1-3 (+LifecycleHooks/+ContentBody/+FatalAlert) 同范式
//    跨 file extension 共享 private 成员, 0 access control 调整
//    0 业务改动, V6.19.3 历史可见
//
//  关联字段 (主 file + extension):
//    - ContentViewModel / GridViewModel (Models/ViewModel)
//    - model.importVM.importDuplicateCheck (ImportViewModel+Properties.swift)
//    - model.undoManager (ContentViewModel+Properties.swift)
//

import Foundation
import SwiftUI

extension ContentView {
    // V5.52-3: @Bindable shadow @State model——macOS 14+ 推荐模式
    //   让 body 内的 $model.X 走 Bindable dynamicMember subscript → Binding<T>
    //   pane builders 也 shadow 一份, 各自 body 范围独立
    // V6.28: Grid 业务 binding 走 bindableGrid (Bindable<GridViewModel>)——Core 仍 bindableModel
    var bindableModel: Bindable<ContentViewModel> { Bindable(model) }
    var bindableGrid: Bindable<GridViewModel> { Bindable(model.grid) }

    // V4.0.0: 抽出 importDuplicateCheck 状态到 binding（让 type-check 过得去）
    // V5.52-4: importDuplicateCheck 走 model, 这里直接构造 binding
    var showingDuplicateCheck: Binding<Bool> {
        Binding(
            get: { model.importVM.importDuplicateCheck != nil },
            set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
        )
    }

    // V4.0.0: 抽出批量删除确认 title（避免 body 内 string interpolation 触发 type-check 超时）
    // V5.52-4: 走 Copy 字典


    // V6.19.3 (P0 #13): 删 7 个 1-line forwarder (checkStorage/createFolderFromAlert/
    //   toggleSortDirection/copyToPasteboard/enterImmersive/enterImmersiveFromSelection/
    //   resetFilters)——caller 走 model.X() 闭包, 节省 7 行净代码 + 文档
    //   保留: syncTitlebarAccessory (有内部 logic) + 注释 (shareSelected 已删 + immersive 注释)

    // V5.52-8: 删 shareSelected (dead code, 0 caller)
    //   NSSharingServicePicker 路径从未被 wire 进来——V3.6.52 之后用 selection.selectedPhotos
    //   现如要加 share, 直接走 macOS 系统菜单 (Finder > Share) 或 toolbar 按钮
    // V6.19.0 (P0 #1): 走 NSSharingServicePicker (多图) + ShareLink (单图 cell 菜单)

    // V5.59-2: 拆出 helper 函数, 避免 .onChange body 复杂导致 type-check 超时
    // V6.95.1 (Part 6): showDetail onChange 路径整体删除, 此注释保留作为历史
    // V6.19.3 (P0 #13): titlebarAccessoryTooltip 1-line forwarder 删了, 这里直接走 model.X
    // V6.74.2: 删 syncTitlebarAccessory helper — TitlebarAccessoryController 整文件删, 无需 AppKit 桥接

    // V5.7: 砍 toggleFavorite()——工具栏 ❤ 收藏按钮已移除
    //   原逻辑：单选切换 / 多选批量反向——通过右键菜单评分 / 筛选 popover 替代

    // V4.8.0: 删 toolbarContent 定义——NSToolbar (AppKit) 接管所有 toolbar items
    // V4.9.1: 删 showViewOptions @State——View Options popover 改用 NSPopover 由 ToolbarController 管
    // V6.74.2: 删 V4.9.1 注释 — NSToolbar / ToolbarController 整文件删, SwiftUI .toolbar 接管所有 toolbar
    //   SwiftUI .toolbar 在 macOS 14+ 是首选实现, 跟 Photos 真版对齐 (.toolbar .primaryAction ⓘ + 9 items)
    //   新 toolbar 配置在 configureNSToolbar(window:) 方法里
    //   （V4.7.1-V4.7.7 7 个 commit 探索 SwiftUI toolbar 限制都失败）

    //             if let target = target {
    //                 sidebarSelection = target
    //             }
    //         }
    //     )
    // }
}
