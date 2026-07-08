//
//  PhotoThumbnailView.swift
//  ImageGallery
//
//  V6.137 (cell refactor): PhotoCellContent sub-view 拆 4 file
//    V6.127.1 → +Helpers.swift (ConditionalDraggableModifier, 35 行)
//    V6.127.2 → +Types.swift (BadgeColor + CellSelectionState, 92 行)
//    V6.127.3 → +Body.swift (PhotoCellContent.bodyContent, 256 行)
//    V6.137.1 → +CellView.swift (dragPreview + imageOrPlaceholder + cellSelectionOverlay, 214 行)
//    V6.137.2 → +CellLogic.swift (9 func/var + retryLoad + scheduleHoverWarmup, 169 行)
//    V6.137.3 → 主 file 收口 — 头注释 + 关联字段
//
//  V4.36.0: 接受 cellSize + 内部按 photoAspectRatio 算 cellHeight
//  V5.16: 改 cellSize → cellWidth + rowHeight (masonry 外部算好)
//  V4.39.0: 从 PhotoGridView.swift 拆出独立文件
//  V6.17.2: 抽 cell 主体 (body + state + env + helpers) 到 PhotoCellContent sub-view
//    解决 V6.17.1 known limitation: 圈选时 cell .draggable 跟 marquee rect 同时显示
//    sub-view 单独 type-check, 加 @Environment(\.isMarqueeActive), 圈选时 .draggable 返 nil
//  V6.95.16 (V-5 T6/T7/T8): 失败态重试 + hover rating 撤回 + 多 cell stack collage
//
//  主 file 现在: PhotoCellContent stored property + @State + @Environment
//    + static let innerCellPadding + 1-line body wrapper
//    + PhotoThumbnailView 公开 API (17 行纯转发)
//
//  关联字段:
//    - PhotoCellContent (主 file private struct) — stored property 跟跨 file extension 共享
//    - PhotoThumbnailView (主 file struct) — 公开 API, 17 行纯转发 (调用方: PhotoGridView / PhotoListView / PhotoTimelineView)
//    - PhotoGridView (Views/Detail/PhotoGridView.swift) — 注入 isMarqueeActive env
//    - PhotoCellContent.bodyContent (Views/Detail/PhotoThumbnailView+Body.swift) — body wrapper
//    - 3 大 view (Views/Detail/PhotoThumbnailView+CellView.swift) — dragPreview + imageOrPlaceholder + cellSelectionOverlay
//    - 9+2 logic func/var (Views/Detail/PhotoThumbnailView+CellLogic.swift) — state helper + aspect + payload + dragCount + retryLoad + scheduleHoverWarmup
//    - 2 type (Views/Detail/PhotoThumbnailView+Types.swift) — BadgeColor + CellSelectionState
//    - 1 helper (Views/Detail/PhotoThumbnailView+Helpers.swift) — ConditionalDraggableModifier
//

import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

// MARK: - V6.17.2: 抽 cell 主体到 PhotoCellContent sub-view
//   主 file 现在只留 stored property + @State + @Environment + 1-line body wrapper
//   业务逻辑 (3 大 view + 11 func/var + 2 type + 1 helper) 全部抽到 +Xxx file
struct PhotoCellContent: View {  // V6.169.4: 改 internal 跨 +CellView 等 extension 访问
    // 透传 props
    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool
    let selection: SelectionState
    let folders: [Folder]
    let allTags: [Tag]
    let cellWidth: CGFloat
    let rowHeight: CGFloat
    let retentionDays: Int
    let layoutMode: ThumbnailLayoutMode
    let sortOption: SortOption
    let onReorder: () -> Void
    let onTap: () -> Void
    let onDoubleTap: () -> Void
    let onShowInfo: () -> Void
    let onDelete: () -> Void
    // V6.22.1 (P2 #2): 旋转闭包 — ContentView 传 { model.rotateSelected(clockwise:) }
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    let onMarkup: () -> Void
    // V6.310 (P0 大重构收口 — 缩略图接线): UserSettings 注入
    //   让 showFavoriteBadge / showFilename / thumbnailCornerRadius 走 settings 驱动
    let settings: UserSettings

    // 内部 state (跟原 PhotoThumbnailView 同)
    // V3.6.26: 异步缩略图加载
    @State var loadedImage: NSImage?  // V6.169.7: internal 跨 +CellView
    // V4.4.0: 加载失败标记
    @State var loadFailed = false  // V6.169.7: internal 跨 +CellView
    // V6.95.16 (V-5 T6): isRetrying 状态 — 重试时显示 progress, 避免双击重复触发
    @State var isRetrying = false  // V6.169.7: internal 跨 +CellView

    // V3.6.10: 键盘聚焦
    // V6.237 A.14 hotfix: private → internal (默认) — PhotoCellContent 跨 file extension 访问 (CellLogic L146 用了)
    //   V6.236 已修 2 处 @State/@Environment private 跨 file, 这条漏扫 (FocusState 也是 property wrapper, 同根因)
    @FocusState var isFocused: Bool
    // V6.65 (Wave 2): hover lift 1.02 + Elevation.subtle → prominent 渐变
    //   Photos.app Sonoma+ 实测: hover 时 cell 微 scale + 阴影加深
    @State var isHovered: Bool = false
    // V6.95.18 (V-5 P2 T11): 拖拽 source 视觉隐藏 (按下时)
    //   Photos.app 真版: 拖出时源 cell 半透明 "被拿起" 感
    //   SwiftUI 限制: .draggable 不暴露 drag session 起始/结束回调
    //   近似方案: DragGesture(minimumDistance: 0) + simultaneousGesture (不抢 .draggable 事件)
    //     - .onChanged { if selection.contains(photo.id) && !isPressing { isPressing = true } }
    //     - .onEnded { if isPressing { isPressing = false } }
    //   只在 selection.contains(photo.id) 启用 — 审计建议 (拖拽中) 视觉隐藏
    //   未选 cell 拖 = marquee 选区 (V6.22.8 conditional .draggable 设计)
    @State var isPressing: Bool = false
    // V6.38.1 (Phase 1): onDelete + showingDeleteConfirm 移除 — 删除不再从 cell 触发
    //   之前 V5.30 加: cell context menu Delete 按钮 → confirmationDialog
    //   现在: 删除从右键菜单搬到 ⌘⌫ (Photos.app 范式), 直接走 model.grid.handleDelete() → batchDeleteConfirm / deleteSinglePhoto
    //   cell 不再需要 per-cell delete confirm dialog

    // Environment
    // V6.376 (P2 #2 修复 #7): modelContext 保留 — closure 路径 用 NotificationCenter 信号
    //   修复前: @Environment modelContext, inline saveWithLog() 静默
    //   修复后: 修复后保留 modelContext (1 file 修正, 0 4 层 plumbing),
    //     saveWithLog 改 onError 闭包, post NotificationCenter 信号, ContentView 监听 → GalleryError toast
    //   修复 0 业务变化: save 失败提示修正, 业务行为 0 变化
    @Environment(\.modelContext) var modelContext  // V6.169.7: internal 跨 +CellView
    @Environment(\.colorScheme) var colorScheme  // V6.169.7: internal 跨 +CellView
    // V6.17.2 NEW: 之前在 PhotoThumbnailView 加不了 (cell body 377 行 type-check timeout)
    //   现在在 sub-view 独立 type-check, 消费 env 修视觉冲突
    @Environment(\.isMarqueeActive) var isMarqueeActive  // V6.169.7: internal 跨 +CellView
    // V6.P1.1 (Phase 1 缩略图打磨, 2026-07-07): 4 → 0——图片就是 cell, 无内距
    //   之前 V3.6.41: 4pt 内距让 cell 有"卡片"感, 配合 selection 边框
    //   macOS Photos 真版: 图片 fill 整个 cell 区域, 0 内距
    //   改: 4 → 0, .padding(PhotoCellContent.innerCellPadding) 删 (无视觉效果)
    static let innerCellPadding: CGFloat = 0
}


// MARK: - PhotoThumbnailView 公开 API (退化为 17 行纯转发)
//   V6.17.2: 之前 800 行 (含 377 行 body), 现在 body 退化为 1 行转发
//   保留所有 stored properties + @Binding (call site 兼容) + 4 个 @Environment
//   V5.28 dead state (currentScale) 已删
struct PhotoThumbnailView: View {
    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool
    let selection: SelectionState
    let folders: [Folder]
    let allTags: [Tag]
    let cellWidth: CGFloat
    let rowHeight: CGFloat
    let retentionDays: Int
    let layoutMode: ThumbnailLayoutMode
    let sortOption: SortOption
    let onReorder: () -> Void
    let onTap: () -> Void
    let onDoubleTap: () -> Void
    let onShowInfo: () -> Void
    let onDelete: () -> Void
    // V6.22.1 (P2 #2): 旋转闭包 — ContentView 传 { model.rotateSelected(clockwise:) }
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    let onMarkup: () -> Void
    // V6.310 (P0 大重构收口): UserSettings 透传
    let settings: UserSettings
    // V6.38.1 (Phase 1): onDelete 移除 — 删除从 cell 入口搬走, 走 ⌘⌫ → handleDelete()

    // V6.376 (P2 #2 修复 #7): modelContext 保留 (1 file 修正, 0 4 层 plumbing)
    //   修复后: CellContextMenuModifier 走 modelContext.saveWithLog(onError:) 发 NotificationCenter 信号
    //     ContentView 监听 → present(GalleryError.photoMetadataUpdateFailed) toast
    @Environment(\.modelContext) var modelContext  // V6.169.7: internal 跨 +CellView
    @Environment(\.colorScheme) var colorScheme  // V6.169.7: internal 跨 +CellView
    // V6.17.2: 之前 line 64-67 注释 "V6.17.2 留" 已实现, @Environment 加在 sub-view
    //   wrapper 不需要 isMarqueeActive (它不消费, 只是转发)

    var body: some View {
        PhotoCellContent(
            photo: photo,
            isInMultiSelect: isInMultiSelect,
            isActive: isActive,
            selection: selection,
            folders: folders,
            allTags: allTags,
            cellWidth: cellWidth,
            rowHeight: rowHeight,
            retentionDays: retentionDays,
            layoutMode: layoutMode,
            sortOption: sortOption,
            onReorder: onReorder,
            onTap: onTap,
            onDoubleTap: onDoubleTap,
            onShowInfo: onShowInfo,
            onDelete: onDelete,
            // V6.22.1 (P2 #2): 旋转闭包 (cell 自己没 model, 转发到 caller)
            onRotateLeft: onRotateLeft,
            onRotateRight: onRotateRight,
            // V6.94.1 (P0 #3): 标注闭包 (context menu "标注..." 项)
            onMarkup: onMarkup,
            // V6.310: 透传 settings
            settings: settings
        )
    }
}
