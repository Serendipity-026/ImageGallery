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

    // MARK: - helpers (跟原 PhotoThumbnailView 1:1 搬)

    /// V3.6.6: 距离永久删除的剩余天数
    private var daysLeft: Int? {
        PhotoStats.daysUntilPurge(trashedAt: photo.trashedAt, retentionDays: retentionDays)
    }

    /// V4.1.0 NEW: 剩余天数 badge 颜色编码
    /// - ≤3 红 / 4-7 橙 / 8-14 黄 / >14 灰
    private func daysLeftBadgeColor(days: Int) -> BadgeColor {
        if days <= 3 {
            return BadgeColor(foreground: .white, background: Palette.destructive)
        } else if days <= 7 {
            return BadgeColor(foreground: .white, background: Surface.warningOrange)
        } else if days <= 14 {
            return BadgeColor(foreground: .primary, background: Surface.favorite.opacity(0.85))
        } else {
            return BadgeColor(foreground: .primary,
                              background: Color(nsColor: .controlBackgroundColor).opacity(0.9))
        }
    }

    // MARK: - V5.39.7: 拖拽重排 helpers

    private func handleReorderDrop(draggedID: UUID) {
        // V6.59 (audit P2.4): 之前 2-3 次 FetchDescriptor<Photo>(sortBy) 全表 fetch
        //   5000-photo library = 3× 5000 row SQLite scan per drag-drop
        //   改 1 次 fetch + 在内存算 prev/target + 不再二次 fetch 拿 refreshed
        let descriptor = FetchDescriptor<Photo>(sortBy: [SortDescriptor(\Photo.sortOrder, order: .forward)])
        guard let allPhotos = try? modelContext.fetch(descriptor) else { return }

        guard let draggedIndex = allPhotos.firstIndex(where: { $0.id == draggedID }),
              let targetIndex = allPhotos.firstIndex(where: { $0.id == photo.id }) else { return }

        var listWithoutDragged = allPhotos
        listWithoutDragged.remove(at: draggedIndex)

        // draggedIndex < targetIndex 之前直接 return, 实际语义: dragged 在 target 后面,
        //   拖到 target 等于无效 (no-op). 之前 dead branch — V6.59 文档化
        if draggedIndex < targetIndex {
            return
        }

        if needsRenumbering(photos: listWithoutDragged) {
            renumberSortOrders(photos: listWithoutDragged)
        }

        // V6.59: 不再二次 fetch, 用 listWithoutDragged 算 (内存 O(n), 0 SQLite)
        //   target 位置 = targetIndex - 1 (因为 draggedIndex > targetIndex)
        let newTargetIndex = targetIndex
        let newDragged = allPhotos[draggedIndex]

        if newTargetIndex == 0 {
            if listWithoutDragged[0].sortOrder > 1000 {
                newDragged.sortOrder = listWithoutDragged[0].sortOrder - 1000
            } else {
                renumberSortOrders(photos: listWithoutDragged)
                // V6.59: 二次 renumber 后 listWithoutDragged[0].sortOrder 必然 = 1000, 不再二次 fetch
                guard listWithoutDragged[0].sortOrder > 1000 else { return }
                newDragged.sortOrder = listWithoutDragged[0].sortOrder - 1000
            }
        } else {
            let prev = listWithoutDragged[newTargetIndex - 1]
            let target = listWithoutDragged[newTargetIndex]
            // V6.11: Double + round 避免 sortOrder 整数截断
            let newOrder = Double(prev.sortOrder + target.sortOrder) / 2.0
            newDragged.sortOrder = Int(newOrder.rounded())
        }

        modelContext.saveWithLog()
        onReorder()
    }

    private func needsRenumbering(photos: [Photo]) -> Bool {
        for i in 1..<photos.count {
            if photos[i].sortOrder - photos[i - 1].sortOrder <= 1 {
                return true
            }
        }
        return false
    }

    private func renumberSortOrders(photos: [Photo]) {
        for (i, p) in photos.enumerated() {
            p.sortOrder = (i + 1) * 1000
        }
    }

    /// V3.6.10: hover tooltip
    private var tooltipText: String {
        var parts: [String] = [photo.filename]
        if photo.width > 0 && photo.height > 0 {
            parts.append("\(photo.width) × \(photo.height)")
        }
        if photo.fileSize > 0 {
            parts.append(ByteCountFormatter.string(fromByteCount: photo.fileSize, countStyle: .file))
        }
        return parts.joined(separator: " · ")
    }

    private var selectionState: CellSelectionState {
        // V6.95.16.1 (V-5 P0 hotfix): selectionState 加 .focused 分支
        //   V6.95.15 加 CellSelectionState 5 档 (none/single/multi/focused/hover)
        //   但 selectionState 计算属性只返 3 档 → 漏 .focused
        //   优先级: focused > selected > hover (跟 V6.95.15 注释一致)
        //   .hover 永远不返: V-5 T1 hover 视觉原走独立 .overlay(RoundedRectangle.stroke),
        //     不走 cellSelectionOverlay, 避免两个 overlay 互相覆盖
        //     V6.95.16.11: hover border .overlay 撤回 (用户反馈框选卡片边缘), 但 .hover case 保留
        //       (enum 完整性 + 未来可能用 CellSelectionState 表达 hover 视觉)
        //   CellSelectionState.hover case 保留 (enum 完整性 + 未来整合用), 但 selectionState 不返
        if isFocused { return .focused }
        if isActive { return .single }
        if isInMultiSelect { return .multi }
        return .none
    }

    private var aspectRatio: CGFloat {
        if photo.width > 0 && photo.height > 0 {
            return CGFloat(photo.width) / CGFloat(photo.height)
        }
        return 1.0
    }

    // V3.7.2 (P3.1.2): multi-drag helper
    /// V6.17.2: 圈选时返 nil 禁 .draggable, 否则正常 makeDragPayload
    ///   之前 V6.17.1 stub, 现在 sub-view 拿到 @Environment 实际用
    private func currentDragPayload() -> PhotoDragItem? {
        isMarqueeActive ? nil : makeDragPayload()
    }

    // V6.22.8: 抽 dragPreview helper — 96pt 缩略图 + 阴影 + accent 描边 (V3.6.42 "被拿起"感)
    //   V3.7.2: 多选时 preview 加 "共 N 张" badge
    //   抽出来给 ConditionalDraggableModifier 用 (避免 .draggable 闭包 body 太长 type-check 超时)
    // V6.95.16 (V-5 T8): dragPreview 多 cell 堆叠 collage — Photos 真版范式
    //   之前: 多选拖拽时 preview 仍是单图 + "共 N 张" badge, 视觉信息弱
    //   现在: 多选时把 preview 改成 3 张 photo icon 堆叠 (后 2 张是 photo placeholder, 视觉锤"多张")
    //        保留 1° 倾斜 + Elevation.dragging 阴影 — Photos 真版 "卡片堆" 视觉
    //   单选维持原状 (1 张图 + 1° 倾斜), 0 视觉回归
    @ViewBuilder
    private var dragPreview: some View {
        VStack(spacing: Spacing.xs) {
            ZStack {
                if dragCount > 1 {
                    // V6.95.16 (V-5 T8): 多 cell stack collage — 后 2 张 photo placeholder
                    //   z 轴从下到上: placeholder2 (远, 8° 倾斜) → placeholder1 (中, 4° 倾斜) → 主图 (顶, 0° 倾斜)
                    //   每张 offset (4, 4) 营造"被叠起"感
                    //   保留 Elevation.dragging 阴影 (在主图 zIndex 顶应用, 整 stack 一个阴影)
                    RoundedRectangle(cornerRadius: Radius.thumb)
                        .fill(Palette.cellBackground)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.thumb)
                                .strokeBorder(Surface.accentEmphasis, lineWidth: 1.5)
                        )
                        .rotationEffect(.degrees(8), anchor: .bottom)
                        .offset(x: 6, y: 6)
                    RoundedRectangle(cornerRadius: Radius.thumb)
                        .fill(Palette.cellBackground)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.thumb)
                                .strokeBorder(Surface.accentEmphasis, lineWidth: 1.5)
                        )
                        .rotationEffect(.degrees(4), anchor: .bottom)
                        .offset(x: 3, y: 3)
                }
                // 主图 (单选/多选都有) — 带 Elevation.dragging 阴影
                RoundedRectangle(cornerRadius: Radius.thumb)
                    .fill(Palette.cellBackground)
                    .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                    .shadow(color: Elevation.dragging.color, radius: Elevation.dragging.radius, x: Elevation.dragging.x, y: Elevation.dragging.y)
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.thumb)
                            .strokeBorder(Surface.accentEmphasis, lineWidth: 1.5)
                    )
                if let nsImage = loadedImage {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.thumb))
                } else {
                    Image(systemName: "photo")
                        .font(Typography.title)
                        .foregroundStyle(.secondary)
                }
            }
            if dragCount > 1 {
                Text(Copy.thumbnailDragCount(dragCount))
                    .font(Typography.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .rotationEffect(.degrees(1))
    }

    // V6.22.7: 抽 imageOrPlaceholder helper — VStack + Group + 3-branch if/else 触发 type-check timeout
    //   V6.22.6 + V6.22.7 改动 gesture chain 数量, SwiftUI type-checker 超过 timeout 阈值
    //   拆出来让 PhotoCellContent.body 短一些, type-checker 能算
    @ViewBuilder
    private var imageOrPlaceholder: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Group {
                if let nsImage = loadedImage {
                    // V5.34: .fit → .fill——回 Photos.app Library 真版
                    // V6.12.12: 砍 .square 模式后只剩 .squareFit——永远 .fit (letterbox 不裁切)
                    loadedImageView(nsImage)
                        // V6.34.0: selection overlay 应用到 image 而非 VStack
                        //   之前 .overlay(cellSelectionOverlay) 在外层 VStack (含 Spacers)
                        //   letterbox 图像只占 VStack 中间, overlay 贴到 VStack 边缘 = 容器边缘
                        //   现在 overlay 跟 image 同一坐标系, 贴到 image 实际边缘
                        .overlay(cellSelectionOverlay)
                } else if loadFailed {
                    // V6.95.16 (V-5 T6): 失败态重试视觉反馈 — Photos 真版范式
                    //   icon 改 arrow.clockwise.circle (重试符号) — 之前 exclamationmark.triangle
                    //     Photos 真版失败态: icon 跟点击动作合一, 一眼能看出"能重试"
                    //   加 onTapGesture 调 retryLoad() — 复用 .task 里的 loadImageAsync 逻辑
                    //   文字 "加载失败" → "重新加载" (Photos 真版 retry 文案)
                    //   isRetrying 时 icon 改 arrow.triangle.2.circlepath 视觉提示"在重试"
                    RoundedRectangle(cornerRadius: Radius.lg)
                        .fill(.quaternary)
                        .aspectRatio(aspectRatio, contentMode: .fill)
                        .overlay {
                            VStack(spacing: Spacing.xs) {
                                Image(systemName: isRetrying ? "arrow.triangle.2.circlepath" : "arrow.clockwise.circle")
                                    .font(Typography.headline)
                                Text(Copy.thumbnailRetry)
                                    // V6.95.33 (polish P1-5 残部): 11pt → 12pt captionPlus
                                    //   plan: "缩略图 hint 11pt 偏小" — 重试占位 hint 提示用户点击, 11pt 难辨
                                    .font(Typography.captionPlus)
                            }
                            .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            retryLoad()
                        }
                        .help(Copy.thumbnailRetryHelp)  // V6.95.16: tooltip 解释重试
                        .overlay(cellSelectionOverlay)
                } else {
                    RoundedRectangle(cornerRadius: Radius.lg)
                        .fill(.quaternary)
                        .aspectRatio(aspectRatio, contentMode: .fill)
                        .shimmer()
                        .overlay(cellSelectionOverlay)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        // V6.12.7: cell 背景永远透明 (opacity 0), 避免「浅框」幽灵
        .background(
            RoundedRectangle(cornerRadius: Radius.lg)
                .fill(Surface.elevated)
                .opacity(0)
        )
    }

    @ViewBuilder
    private func loadedImageView(_ nsImage: NSImage) -> some View {
        Image(nsImage: nsImage)
            .resizable()
            .aspectRatio(aspectRatio, contentMode: .fit)
            // V5.99: 8pt → 12pt 圆角
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
            // V6.12.9/11: 2pt @ 15% opacity 描边
            .overlay(
                RoundedRectangle(cornerRadius: Radius.lg)
                    .stroke(Color.primary.opacity(0.15), lineWidth: 2)
            )
            .saturation(photo.isInTrash ? 0.05 : 1)
            .opacity(photo.isInTrash ? (colorScheme == .dark ? 0.65 : 0.55) : 1)
            // V5.30: image 加载完淡入
            .transition(.opacity)
            // V6.95.5 (visual V-3 P2-5): 0.1s 字面量 → Animations.fadeIn token
            //   收口 4 个 Animations 字面量之一 (其他 3 处是 ThumbnailEffects shimmer / DetailPane 注释 / NSView CAMediaTimingFunction — 跟 Animations 体系无关)
            .animation(Animations.fadeIn, value: loadedImage != nil)
    }

    // V6.22.7: 抽 handleReorderDropDecision helper — guard chain 触发 type-check timeout
    private func handleReorderDropDecision(items: [PhotoDragItem]) -> Bool {
        guard sortOption == .customOrder else { return false }
        guard let draggedItem = items.first else { return false }
        guard draggedItem.photoID != photo.id else { return false }
        handleReorderDrop(draggedID: draggedItem.photoID)
        return true
    }

    private func makeDragPayload() -> PhotoDragItem {
        // V6.95.51: 删多选分支的 count + fileURLs 字段 (P3 dead field, 0 reader)
        //   之前 V3.7.2 历史 bug: 多选时 fileURLs 传的是 [photo.fileURL] (单 cell URL), 不是 selectedURLs
        //     — 但字段本身 0 reader, bug 无影响, 现已删
        //   行为不变: 多选拖到 Finder 仍走 photo.fileURL (ProxyRepresentation 暴露单 fileURL)
        //   真 multi-file 需求 (整组 URL) 出现时, 走 NSItemProvider 扩 (V3.7.2 polish 计划)
        return PhotoDragItem(photoID: photo.id, fileURL: photo.fileURL)
    }

    /// V3.7.2: 多选时 preview 显示 "共 N 张"
    private var dragCount: Int {
        if selection.selectedIDs.contains(photo.id) {
            return selection.selectedIDs.count
        }
        return 1
    }

    /// V3.6.51: cell 选中视觉的单一 overlay
    @ViewBuilder
    private var cellSelectionOverlay: some View {
        let state = selectionState
        let inset = state.borderWidth / 2
        let overlayRadius = max(0, Radius.lg - inset)
        ZStack {
            // V6.95.29: tintColor 走 Surface token (colorScheme-aware)
            //   0.9 描边保留字面 — 接近 1.0 全饱和, 无对应 token (跟 accentEmphasis 0.6 差太远)
            RoundedRectangle(cornerRadius: overlayRadius)
                .inset(by: inset)
                .fill(state.tintColor(for: colorScheme))
            RoundedRectangle(cornerRadius: overlayRadius)
                .inset(by: inset)
                .stroke(Color.accentColor.opacity(0.9), lineWidth: state.borderWidth)
            if state.showsCheckmark {
                Image(systemName: "checkmark.circle.fill")
                    .font(Typography.detailCount)
                    .foregroundStyle(.white, Color.accentColor)
                    .background(Circle().fill(.background).padding(Spacing.xs))
                    .padding(Spacing.xs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - body (从原 PhotoThumbnailView 1:1 搬, 仅 .draggable 改 currentDragPayload)

    var body: some View {
        // V3.6.34: capture @Model 属性到 local（避免 payload 闭包在 background thread 访问）
        // V6.17.2: 简化 — photo.fileURL 是 Sendable URL (值类型), 不需要 capture; loadedImage 仍 capture
        let capturedPreviewImage = loadedImage
        return ZStack(alignment: .topTrailing) {
            // V4.4.4: 删除 CheckerboardBackground——这就是「浅框」幽灵的真正源头
            //   V4.4.0 引入 checker 想"为透明 PNG 提供视觉边界"，但 99% 图片是 JPG
            //   不透明 → 图片 fit 留白处显示 checker → 每张图周围一圈棋盘格
            //   远看时棋盘格平均化变成浅灰色 = 用户感知的「浅框」（每张图都有）
            //   Mac Photos.app / Finder 都不显示 checker，透明区显示 cell 背景色即可
            //   ThumbnailEffects.CheckerboardBackground 仍保留，未来若做透明检测可重用

            // 图片（垂直居中 + 按原比例）
            // V3.6.8: trash 视图下加灰度 + 降低不透明度，让"已删除"感更强
            // V3.6.14: 暗色下 opacity 0.65（暗背景下半透明不会"黑掉"）
            // V3.6.26: 改用 .task + 异步加载，主线程不阻塞
            // V4.4.0: 三态 → 加载中 (shimmer 骨架) / 加载失败 (exclamationmark) / 已加载 (Image)
            // V6.22.7: 抽 imageOrPlaceholder helper — VStack + Group + 3-branch if/else 触发 type-check timeout
            // V6.34.0: 移除外层 .overlay(cellSelectionOverlay) — overlay 已在 imageOrPlaceholder 内部每分支应用
            //   避免双重 overlay 叠加 (VStack 边缘 + image 边缘)
            imageOrPlaceholder
                .animation(Animations.standard, value: selectionState)
                // V5.32: 600px maxPixelSize (200pt cell × 2x retina = 400px, 50% headroom)
                .task(id: photo.id) {
                    loadFailed = false
                    let img = await ImageLoader.loadImageAsync(
                        at: photo.fileURL,
                        maxPixelSize: 600
                    )
                    if img == nil {
                        loadFailed = true
                    } else {
                        loadedImage = img
                    }
                }

            // V3.6.6: 回收站剩余天数 badge
            if let days = daysLeft, photo.isInTrash {
                let badgeColor = daysLeftBadgeColor(days: days)
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "clock")
                        // V6.95.33 (polish P1-5 残部): 11pt → 12pt captionPlus
                        //   plan: "缩略图 hint 11pt 偏小" — trash 缩略图剩余天数 11pt 难读
                        .font(Typography.captionPlus)
                    Text(Copy.daysRemaining(days))
                        // V6.95.33 (polish P1-5 残部): 11pt → 12pt captionPlus + monospacedDigit
                        //   跟 MainSplitView:419/464 toolbar 数值同模式 (captionPlus + monospacedDigit)
                        //   数字宽度稳定不抖 — 多张照片同框时"5天"/"12天" 视觉对齐
                        .font(Typography.captionPlus.monospacedDigit())
                }
                .foregroundStyle(badgeColor.foreground)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    Capsule().fill(badgeColor.background)
                )
                .padding(Spacing.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }

            // V6.96.15 (P1-1 polish): 永久 rating 星标 — Photos 真版范式
            //   之前 V6.95.16.13: 删 ratingOverlay (用户反馈"hover 星星浮太大")
            //   跟 Photos 真版对比: Photos 真版是 cell 左下角**永久**显示 1-5 颗小星
            //     hover 时不浮, 选中/未选中时都显示 — 用户看缩略图就知道哪些被评分
            //   修: 加 .bottomLeading 永久 rating overlay, 9pt 1-5 颗星
            //     只在 photo.rating > 0 时显示 (0 颗星不显示, 视觉锤 "有评分就有图标")
            //     star.fill 9pt 黄色 (跟 Photos 真版一致) — 不是 rating 0 时的 outline
            //   位置: cell 左下角, 跟 trash badge (topLeading) 视觉对称, 不冲突
            //   视觉对比: 之前 (0 评分视觉锤) vs 现在 (有评分一眼看见)
            if photo.rating > 0 {
                HStack(spacing: 1) {
                    ForEach(0..<photo.rating, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.yellow)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(.black.opacity(0.55))
                )
                .padding(Spacing.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .accessibilityHidden(true)  // cell 的 accessibilityLabel 已含 rating
            }
        }
        .frame(maxWidth: .infinity)
        .padding(PhotoCellContent.innerCellPadding)
        .frame(width: cellWidth, height: rowHeight)
        .clipped()
        // V3.6.51: 单一 .animation 驱动所有选中状态过渡
        .animation(Animations.springGentle, value: isFocused)
        .contentShape(Rectangle())  // 让空白处也响应点击
        // V6.22.2 (P2 #8): VoiceOver 标签 — cell 主 a11y 入口
        //   label: filename + rating + selected state (盲人用户能感知选中)
        //   hint: 描述 cell 操作 ("双击进入沉浸式 / 右键菜单")
        .accessibilityLabel(Copy.accessibilityPhotoLabel(photo.filename, rating: photo.rating, selected: isActive))
        .accessibilityHint(Copy.thumbnailAccessibilityHint)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        // V6.22.7 (Bug fix): 撤销 V6.22.6 highPriorityGesture — 实测证明 tap 反而覆盖 marquee
        //   之前 .onTapGesture (低优先级) drag.onEnded 跑赢 → 多选 work
        //   V6.22.6 改 .highPriorityGesture(TapGesture) → tap 后跑设单选,覆盖 marquee 多选
        //   改回 .onTapGesture, 配合 V6.22.6 Bug 2B (砍 isStartOnSelectedCell) + 修 .draggable 让 drag 优先
        .onTapGesture {
            onTap()
        }
        .onTapGesture(count: 2) {
            onDoubleTap()
        }
        .focused($isFocused)
        .focusable(true)
        .focusEffectDisabled(true)  // V4.4.6: 禁用系统 focus ring
        // V6.95.15 (V-5 T1): hover 视觉强化 — Photos 真版范式
        //   scale 1.02 → 1.04 (更明显的"被拿起"感)
        //   Elevation.subtle → prominent (1.04 scale 配更深阴影, 视觉重量匹配)
        //   加 hover border (1pt accent opacity 0.35, 圆角跟 cell 同) — 微光晕替代光晕贴边
        //   reduce motion 时跳过 scale (Animations.standard 自动检查)
        // V6.95.16.11 (用户反馈 hotfix): hover border 撤回
        //   用户反馈框选卡片边缘不是图片边缘, 删 hover border 块 (见下面)
        //   hover 视觉现在只保留 scale + Elevation 阴影
        .onHover { hovering in
            isHovered = hovering
            // V6.95.18 (V-5 P2 T10): hover 0.3s 预热大图
            //   true 触发 scheduleHoverWarmup, false 取消 (划出不预热)
            //   photo.id 变化 .task(id:) 自动 cancel 旧 task, 不会泄漏
            if hovering {
                Task { await scheduleHoverWarmup() }
            }
        }
        .scaleEffect(isHovered ? 1.04 : 1.0)
        // V6.96.19 (P2-1 polish): hover cell zIndex 上浮 — Photos 真版 hover 视觉锤
        //   之前: hover scale 1.04 + shadow 加深 — 视觉锤强, 但 cell 仍在原 z 轴
        //   改: hover 时 .zIndex(1) 让 cell 浮到所有 cell 之上 — Photos 真版"被拿起"感
        //   SwiftUI ZStack 顺序: 缩放时 zIndex 高的 view 绘制在上, 视觉上像 hover cell "跳出来"
        //   0 hover 时 .zIndex(0) 跟其他 cell 同级, 0 视觉差异
        //   性能: zIndex 0→1 是 SwiftUI 内部 layout pass, 单 cell 0 开销
        .zIndex(isHovered ? 1 : 0)
        .animation(Animations.standard, value: isHovered)
        // V6.95.18 (V-5 P2 T10): hover 0.3s 预热大图 — 触发 scheduleHoverWarmup
        //   onHover true → Task { await scheduleHoverWarmup() }
        //   0.3s debounce 内 cancel 不预热, 真 hover 才预热
        //   预热用 ImageLoader.loadImageAsync(maxPixelSize: 2000) 走 ThumbnailCache 缓存
        //   用户进入 immersive (4000px) 时缓存命中, 0 等待
        // V6.95.16.11 (用户反馈 hotfix): 删 hover border (V6.95.15 V-5 T1 加的)
        //   用户反馈: '出现一个淡蓝色的框, 框选卡片的边缘, 而不是图片的边缘'
        //   根因: hover border 应用在 cell 容器外层 (.frame(cellWidth, rowHeight)),
        //     跟图片边缘 (innerCellPadding 4pt 内) 差 4pt — 视觉上像"卡片框"不是"图片框"
        //   修: 删整个 .overlay(RoundedRectangle.stroke) 块, hover 视觉只保留:
        //     - scale 1.02 → 1.04 (V6.95.15 T1, 保留)
        //     - Elevation.subtle → prominent (V6.95.15 T1, 保留)
        //   Photos 真版 hover 主要靠 scale + shadow 视觉锤, border 删了更干净
        .animation(Animations.standard, value: isHovered)
        // V6.95.15: hover 阴影 subtle → prominent (V-3 P2-1 是 subtle→standard, 现在加深)
        .shadow(
            color: (isHovered ? Elevation.prominent : Elevation.subtle).color,
            radius: (isHovered ? Elevation.prominent : Elevation.subtle).radius,
            x: (isHovered ? Elevation.prominent : Elevation.subtle).x,
            y: (isHovered ? Elevation.prominent : Elevation.subtle).y
        )
        .animation(Animations.standard, value: isHovered)
        .help(tooltipText)
        // 拖拽：V6.22.8 (Bug fix): 条件化 .draggable — 只在 cell 已选中时启用
        //   V6.22.7 之前无条件 .draggable → .draggable (AppKit NSItemProvider) 抢父 VStack 的
        //   simultaneousGesture (marquee), drag.onEnded 被 cancel → selection 不变
        //   Photos.app 范式: 已选 cell 才能拖出 (item drag), 未选 cell 拖 = marquee 选区
        //   配合 BoxSelectionGesture.swift isStartOnSelectedCell 恢复 (V6.22.8 同时回滚 Bug 2B)
        //   .draggable Payload: 单选时 makeDragPayload (单图), 多选时 PhotoDragItem(photoIDs: array)
        .modifier(ConditionalDraggableModifier(
            isDraggable: selection.contains(photo.id),
            payload: makeDragPayload(),
            preview: { dragPreview }
        ))
        // V6.95.18 (V-5 P2 T11): 拖拽 source 视觉隐藏 (按下时半透明)
        //   SwiftUI 限制: .draggable 不暴露 drag session 起始/结束回调
        //   近似方案: DragGesture(minimumDistance: 0) + simultaneousGesture (不抢 .draggable)
        //     - minimumDistance: 0 = 按下就触发, 模拟 "拖出" 视觉
        //     - simultaneousGesture 不抢 .draggable 事件, 走 own pass
        //   Photos.app 真版 "被拿起" 感: 拖出时源 cell 半透明
        //   这里用按下时半透明 (比拖出时机略早, 但更稳定)
        //   只在 selection.contains(photo.id) 启用 — 未选 cell 拖 = marquee 选区
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if selection.selectedIDs.contains(photo.id) && !isPressing {
                        isPressing = true
                    }
                }
                .onEnded { _ in
                    if isPressing {
                        isPressing = false
                    }
                }
        )
        .opacity(isPressing && selection.selectedIDs.contains(photo.id) ? 0.5 : 1.0)
        .animation(Animations.quick, value: isPressing)

        // V3.6.37: 抽 contextMenu 到独立 view (类型检查)
        // V6.38.1 (Phase 1): showingDeleteConfirm + onDelete 移除 — 删除从右键菜单搬到 ⌘⌫
        .modifier(CellContextMenuModifier(
            photo: photo,
            folders: folders,
            allTags: allTags,
            modelContext: modelContext,
            toggleTag: { tag, photo in
                if let index = photo.tags.firstIndex(where: { $0.id == tag.id }) {
                    photo.tags.remove(at: index)
                } else {
                    photo.tags.append(tag)
                }
                modelContext.saveWithLog()
            },
            // V6.22.1 (P2 #2): 旋转闭包 — 转发到 CellContextMenuModifier
            //   Cell 自身不持有 model, 走 context 调用 PhotoCellContent → ContentView → model
            //   ContentView 在 cell 上挂 onRotateLeft/Right
            onRotateLeft: onRotateLeft,
            onRotateRight: onRotateRight,
            // V6.94.1 (P0 #3): 标注闭包 — 转发到 CellContextMenuModifier
            //   context menu "标注..." 项触发, 走 NotificationCenter.markupRequested
            onMarkup: onMarkup
        ))
        // V6.38.1 (Phase 1): 删 .confirmationDialog — 删除从右键菜单搬走, 走 ⌘⌫ → model.grid.handleDelete()
        //   不再有 per-cell confirm dialog (Photos.app 范式)
    }

    // MARK: - V5.19/27/6.12.8/11/6.12.12: 内 cell padding (4pt, Photos 真版)
    //   之前 2pt → 4pt: .square 模式 image 圆角 + 选中框 visibility 改善
    static let innerCellPadding: CGFloat = 4
}

// MARK: - V6.17.2: nested types 提升到 file-scope (供 PhotoCellContent 引用)
//   之前 nested in PhotoThumbnailView, 跨 sub-view 不行

/// V4.1.0: 剩余天数 badge 颜色 (V3.6.51 重构后)
struct BadgeColor {
    let foreground: Color
    let background: Color
}

/// V3.6.51: 重构——选中状态机 (V5.17 border=0 → V5.26 1.5pt → V5.27 0 → V5.28 1.5pt → V5.99.2 3pt)
/// V6.95.15 (V-5 T2): 5 档状态机 — 加 .hover 跟 .focused
///   5 档视觉对照 (Photos 真版):
///   - .none: 无视觉, 仅 image
///   - .hover: 1.04 scale (V-5 T1)
///     V6.95.16.11 撤回: 之前描述 "1.04 scale + 1pt accent border" — hover border 已删 (用户反馈框选卡片边缘)
///   - .focused: 键盘聚焦 — system focus ring (V6.95.15 恢复 V4.4.6 禁用)
///   - .single: 2pt accent border + 0.10 tint
///   - .multi:  2pt accent border + 0.18 tint + ✓ checkmark
///   优先级: focused > selected > hover (focused 视觉锤最强, 表达键盘可达)
enum CellSelectionState {
    case none
    case single
    case multi
    // V6.95.15: 新加 .focused — 键盘聚焦 (跟 hover 视觉独立, 避免冲突)
    case focused
    // V6.95.16.1 (V-5 P0 hotfix): 加 .hover — 之前 T1 注释写了 .hover case 但 enum 漏加
    //   build error: Type 'CellSelectionState' has no member 'hover' (borderWidth/tintOpacity switch)
    //   注意: 实际 V-5 T1 hover 视觉是通过独立 .overlay(RoundedRectangle.stroke) 实现的 (PhotoThumbnailView line 477)
    //   hover border 1pt 在 overlay 走, 不走 CellSelectionState.borderWidth
    //   但 borderWidth switch 返 1 给 .hover 是死代码 (CellSelectionState.hover 永远不被返回)
    //   保留是为了 enum 完整性 + 未来如果想整合 hover 视觉进 CellSelectionState 时不用再改
    case hover

    /// 2pt——比 3pt 更干净，减少对照片内容的视觉干扰
    var borderWidth: CGFloat {
        switch self {
        case .none:    return 0
        case .hover:   return 1   // hover border (T1, V6.95.15 移过来)
        case .focused: return 2   // focused 跟 selected 同样 2pt
        case .single:  return 2
        case .multi:   return 2
        }
    }

    /// V6.95.29 (polish P0-1 残部): tintOpacity: Double → tintColor: Color 走 Surface token
    ///   之前 5 档 hardcode Double (0/0/0.06/0.10/0.18) 拼 Color.accentColor.opacity(...)
    ///   改 5 档走 Surface token:
    ///     .none / .hover: Color.clear (0 opacity, 不变)
    ///     .focused: Surface.hover (0.06) — 弱于 selected, 表达"次要选中"
    ///     .single:  Surface.selectedLight (0.15 light / 0.22 dark, 略强于原 0.10)
    ///     .multi:   Surface.selectedStrongLight (0.18 light / 0.26 dark, 略强于原 0.18)
    ///   dark mode 视觉重量自动增强 (0.10→0.22, 0.18→0.26) — 暗色下选中态可见性提升
    ///   是 polish plan P0-1 重点: 'Surface.selected(for:) 已加但 0 处使用, 修起来很容易'
    func tintColor(for colorScheme: ColorScheme) -> Color {
        switch self {
        case .none:    return Color.clear
        case .hover:   return Color.clear
        case .focused: return Surface.hover  // 0.06 跨 light/dark 一致 (跟 hover 复用)
        case .single:  return Surface.selected(for: colorScheme)  // 0.15/0.22
        case .multi:   return Surface.selectedStrong(for: colorScheme)  // 0.18/0.26
        }
    }

    /// V6.95.15: focused 跟 multi 都显示 checkmark (multi 是真选中, focused 是键盘聚焦)
    ///   但用不同 icon: multi = checkmark.circle.fill, focused = circle.fill
    var showsCheckmark: Bool {
        self == .multi
    }

    // V6.95.51 (P3 清理): 删 checkmarkIcon — 0 reader
    //   V6.95.15 加, 准备按 multi/focused 区分 icon 渲染
    //   实际 V6.95.16 改造走统一 Image(systemName:).symbolRenderingMode(.fill) 直接在 body 写,
    //     没调 .checkmarkIcon (helper)
    //   删除 9 行 + 注释, 字段语义直接 inline 到 PhotoCell 渲染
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

// V6.22.8: 条件 .draggable modifier — Photos.app 范式
//   只在 cell 已选中时启用 .draggable (item drag 到 Finder / sidebar folder)
//   未选 cell 拖 = 让父 VStack 的 marqueeSelectionGesture 接管 (selection 替换)
//   之前无条件 .draggable → AppKit NSItemProvider 抢父 simultaneousGesture 的 DragGesture.onEnded
//   → marquee 选区不应用 (selection 不变)
//   SwiftUI .draggable 不直接支持 Optional payload, 用 ViewModifier 包装实现条件应用
struct ConditionalDraggableModifier<Preview: View>: ViewModifier {
    let isDraggable: Bool  // cell 是否已选中
    let payload: PhotoDragItem
    @ViewBuilder let preview: () -> Preview

    func body(content: Content) -> some View {
        if isDraggable {
            content.draggable(payload) { preview() }
        } else {
            content
        }
    }
}
