//
//  PhotoThumbnailView.swift
//  ImageGallery
//
//  V4.36.0: 接受 cellSize (column width) + 内部按 photoAspectRatio 算 cellHeight
//    旧 cellHeight 固定 170pt → 竖向照片上下留白 / 横向照片左右留白
//    新 cellHeight = cellSize / aspectRatio → image 完全填满 cell 无留白
//
//  V5.16: 改 cellSize → cellWidth + rowHeight（masonry 外部算好）
//    旧公式 cellHeight = cellSize / aspectRatio → 行底部参差（截图 23）
//    新 row 高度统一 = rowHeight，cell 宽度 = rowHeight × photo.aspectRatio
//    MasonryRow 算好每行 cell 宽传入——行内 cell 高齐
//
//  V4.39.0: 从 PhotoGridView.swift 拆出独立文件
//    PhotoGridView 1180 → 580 行（V4.10.0 ContentView 拆分模式延续）
//    PBXFileSystemSynchronizedRootGroup 自动同步——无需改 pbxproj
//
//  整个文件是单个缩略图 cell 的完整渲染：图片 + 选中视觉 + 收藏星标 +
//  回收站天数 badge + 多选 ✓ + contextMenu + 拖拽 + tooltip + hover 缩放
//
//  V6.95.16 (V-5 T6): 失败态重试视觉反馈
//    - icon exclamationmark.triangle → arrow.clockwise.circle (重试符号)
//    - 加 onTapGesture 调 retryLoad() — 失败态点 cell 即重试, Photos 真版范式
//    - 抽 retryLoad() 私有函数, isRetrying 防双击
//    - Copy.thumbnailLoadFailed → Copy.thumbnailRetry 文案 (新 key)
//
//  V6.95.16 (V-5 T7): hover cell 底部评分星星浮 [V6.95.16.13 撤回]
//    - 实施 hover cell 时底部浮 5 颗星 + click 设评分 + 已评分 cell 永远显示
//    - V6.95.16.12 缩到 9pt 还是"大", V6.95.16.13 删整个 ratingOverlay 调用 + 私有函数
//    - 评分仍可设: context menu (CellContextMenuModifier) + accessibility action
//    - 视觉: 缩略图区不再 hover 浮星星, 更干净
//    - 不影响 CellSelectionState 5 档 (T2 保留, enum 完整性)
//
//  V6.95.16 (V-5 T8): 拖拽多 cell preview 强化 — Photos 真版 stack collage
//    - 多选 (dragCount > 1) 时 preview 改 3 张 photo icon 堆叠 (8°/4°/0° 倾斜 + offset)
//    - 单选维持原状 (单图 + 1° 倾斜), 0 视觉回归
//    - 保留 Elevation.dragging 阴影 + accent 描边 — Photos 真版"卡片堆"视觉
//
//  V6.17.2: 抽 cell 主体 (body + state + env + helpers) 到 PhotoCellContent sub-view
//    解决 V6.17.1 known limitation: 圈选时 cell .draggable 跟 marquee rect 同时显示
//    sub-view 单独 type-check, 加 @Environment(\.isMarqueeActive), 圈选时 .draggable 返 nil
//    视觉冲突彻底修
//

import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

// MARK: - V6.17.2: 抽 cell 主体到 PhotoCellContent sub-view
//
//  解 V6.17.1 known limitation (圈选时 cell .draggable 跟 marquee rect 同时显示)
//  之前: body 377 行 + 多个 modifier chain → SwiftUI type-check timeout
//  之前: 不能加 @Environment(\.isMarqueeActive) (V6.17.1 注释 line 64-67)
//  现在: 主体 377 行移到独立 private struct, 单独 type-check 不超时
//  现在: sub-view 加 @Environment(\.isMarqueeActive), 圈选时 .draggable 返 nil
//
//  调用方: PhotoThumbnailView 退化为 17 行纯转发
//  Env 传播: PhotoGridView 2 个 layout 注入 .environment(\.isMarqueeActive, ...)
//  行为变化: 圈选时 cell 不再 .draggable (visual conflict 消失)
private struct PhotoCellContent: View {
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
    // V6.22.1 (P2 #2): 旋转闭包 — ContentView 传 { model.rotateSelected(clockwise:) }
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    // V6.94.1 (P0 #3): 标注闭包 — ContentView 传 { NotificationCenter.default.post(name: .markupRequested) }
    //   context menu "标注..." 项触发, ContentView 在 .onReceive 监听
    let onMarkup: () -> Void

    // 内部 state (跟原 PhotoThumbnailView 同)
    // V3.6.26: 异步缩略图加载
    @State private var loadedImage: NSImage?
    // V4.4.0: 加载失败标记
    @State private var loadFailed = false
    // V6.95.16 (V-5 T6): isRetrying 状态 — 重试时显示 progress, 避免双击重复触发
    @State private var isRetrying = false

    /// V6.95.16 (V-5 T6): 失败点击重试 — 复用 .task 里的 loadImageAsync 逻辑
    ///   isRetrying 防双击: 第一次触发后到 await 完成才允许下一次 (避免 race)
    ///   Photos 真版失败态: 点击 icon 即重试, 不需 dialog
    private func retryLoad() {
        guard !isRetrying else { return }
        isRetrying = true
        loadFailed = false
        Task {
            let img = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: 600
            )
            if img == nil {
                loadFailed = true
            } else {
                loadedImage = img
            }
            isRetrying = false
        }
    }

    /// V6.95.18 (V-5 P2 T10): hover 0.3s 预热大图
    ///   - cell hover 0.3s 后调 ImageLoader.loadImageAsync(maxPixelSize: 2000)
    ///   - 比 thumbnail 600 大 3.3x, 介于 thumbnail 跟 immersive 4000 之间
    ///   - 进入 immersive 缓存命中, 0 等待; 拖出 preview / 滚动快时也享受
    ///   - debounce 0.3s: 鼠标划过不算, 真 hover 才预热
    ///   - 预热用 ThumbnailCache 缓存 (跟 thumbnail 共享 NSCache, 走 LRU)
    ///   - cancel 任务: photo.id 变化 / cell 消失 (Task 自动取消)
    private func scheduleHoverWarmup() async {
        do {
            try await Task.sleep(nanoseconds: 300_000_000)  // 0.3s debounce
        } catch {
            return  // task 被取消 (cell 消失 / photo 变化)
        }
        // 预热 2000px — 比 thumbnail 大, 比 immersive 小
        _ = await ImageLoader.loadImageAsync(
            at: photo.fileURL,
            maxPixelSize: 2000
        )
    }
    // V3.6.10: 键盘聚焦
    @FocusState private var isFocused: Bool
    // V6.65 (Wave 2): hover lift 1.02 + Elevation.subtle → prominent 渐变
    //   Photos.app Sonoma+ 实测: hover 时 cell 微 scale + 阴影加深
    @State private var isHovered: Bool = false
    // V6.95.18 (V-5 P2 T11): 拖拽 source 视觉隐藏 (按下时)
    //   Photos.app 真版: 拖出时源 cell 半透明 "被拿起" 感
    //   SwiftUI 限制: .draggable 不暴露 drag session 起始/结束回调
    //   近似方案: DragGesture(minimumDistance: 0) + simultaneousGesture (不抢 .draggable 事件)
    //     - .onChanged { if selection.contains(photo.id) && !isPressing { isPressing = true } }
    //     - .onEnded { if isPressing { isPressing = false } }
    //   只在 selection.contains(photo.id) 启用 — 审计建议 (拖拽中) 视觉隐藏
    //   未选 cell 拖 = marquee 选区 (V6.22.8 conditional .draggable 设计)
    @State private var isPressing: Bool = false
    // V6.38.1 (Phase 1): onDelete + showingDeleteConfirm 移除 — 删除不再从 cell 触发
    //   之前 V5.30 加: cell context menu Delete 按钮 → confirmationDialog
    //   现在: 删除从右键菜单搬到 ⌘⌫ (Photos.app 范式), 直接走 model.grid.handleDelete() → batchDeleteConfirm / deleteSinglePhoto
    //   cell 不再需要 per-cell delete confirm dialog

    // Environment
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    // V6.17.2 NEW: 之前在 PhotoThumbnailView 加不了 (cell body 377 行 type-check timeout)
    //   现在在 sub-view 独立 type-check, 消费 env 修视觉冲突
    @Environment(\.isMarqueeActive) private var isMarqueeActive


    //   之前 2pt → 4pt: .square 模式 image 圆角 + 选中框 visibility 改善
    static let innerCellPadding: CGFloat = 4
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
    // V6.22.1 (P2 #2): 旋转闭包 — ContentView 传 { model.rotateSelected(clockwise:) }
    let onRotateLeft: () -> Void
    let onRotateRight: () -> Void
    // V6.94.1 (P0 #3): 标注闭包 — ContentView 传 { NotificationCenter.default.post(name: .markupRequested) }
    //   context menu "标注..." 项触发, 走 NotificationCenter
    let onMarkup: () -> Void
    // V6.38.1 (Phase 1): onDelete 移除 — 删除从 cell 入口搬走, 走 ⌘⌫ → handleDelete()

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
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
            // V6.22.1 (P2 #2): 旋转闭包 (cell 自己没 model, 转发到 caller)
            onRotateLeft: onRotateLeft,
            onRotateRight: onRotateRight,
            // V6.94.1 (P0 #3): 标注闭包 (context menu "标注..." 项)
            onMarkup: onMarkup
        )
    }
}

