//
//  PhotoThumbnailView+Body.swift
//  ImageGallery
//
//  V6.127.3: 抽 PhotoCellContent.bodyContent (var body) 到独立 file
//    跟 V6.119-126 范式平行 — extension 跨 file 抽 computed var 范式 (跟 V6.124 / V6.126.3 bodyContent 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (协议 requirement)
//
//  关联字段:
//    - PhotoCellContent struct 本身留主 file (L61-66 struct 头 + 1-line body wrapper + L664 struct close)
//    - PhotoCellContent 的所有 stored property + @Environment + private func (retryLoad / scheduleHoverWarmup /
//      daysLeftBadgeColor / loadedImageView / makeDragPayload) 都在主 file (property wrapper 不可 extension 内 declare)
//    - BadgeColor + CellSelectionState 已在 V6.127.2 抽到 +Types.swift
//    - ConditionalDraggableModifier 已在 V6.127.1 抽到 +Helpers.swift
//

import Foundation
import SwiftUI

extension PhotoCellContent {
    // MARK: - body

    var bodyContent: some View {
        // V6.166.34.7: 删 unused capturedPreviewImage — Swift 6 strict mode 报 "Initialization of immutable value was never used"
        //   之前: V3.6.34 capture loadedImage 给 background closure 用; V6.17.2 后 body 实际不再读 capturedPreviewImage
        //   修: 删 let capturedPreviewImage, loadedImage 是 struct property 直接访问, no capture needed
        //   行为兼容: loadedImage 在 body 内 @MainActor context 读, 跟原 capture-then-read 等价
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
            // V6.416 (bug fix, 2026-07-05): 拆 .task 闭包 + helper 防 type-check timeout
            //   之前: imageOrPlaceholder.animation(...) { let cacheQuality; let cellMaxPixelSize }.task { ... }
            //   Xcode 26.6 在 view builder 里把 `let` 紧跟 .animation 后接 .task 触发 'unable to type-check in reasonable time'
            //   (跟 V6.22.7 / V6.238 / V6.239 范式续)
            //   修法: 抽 cellMaxPixelSize() helper 让 view builder 短一些, 闭包内直接调
            imageOrPlaceholder
                .animation(Animations.standard, value: selectionState)
                .task(id: photo.id) {
                    loadedImage = nil
                    loadFailed = false
                    let img = await ImageLoader.loadImageAsync(
                        at: photo.fileURL,
                        maxPixelSize: cellMaxPixelSize(),
                        // V6.312: cell initial load 走 settings 驱动
                        useAsync: settings.asyncThumbnailCache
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
                    Image(systemName: IconNames.clock)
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
                .padding(.horizontal, Spacing.xsPlus)
// V6.229 audit mark: padding 3 字面量保留 — thumbnail body 紧凑 padding, Photos 范式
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
                        Image(systemName: IconNames.starFill)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.yellow)
                    }
                }
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, Spacing.xxs)
                .background(
                    Capsule()
                        .fill(.black.opacity(0.55))
                )
                .padding(Spacing.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .accessibilityHidden(true)  // cell 的 accessibilityLabel 已含 rating
            }

            // V6.310 (P0 大重构收口 — 缩略图接线): showFavoriteBadge
            //   settings.showFavoriteBadge=true 且 photo.isFavoriteComputed=true 时, cell 右上角显示心形 badge
            //   跟 macOS Photos 真版一致 (Photos.app 缩略图右上角有收藏心形)
            //   isFavoriteComputed 是 rating >= 5 单一真相源 (V6.75 范式)
            // V6.418 (bug fix, 2026-07-05): 抽 favoriteBadge helper 防 type-check timeout
            //   之前: inline HStack + Image + 12 modifier chain 在 view builder 里触发
            //     Xcode 26.6 type-checker timeout (跟 V6.238 / V6.239 / V6.247 范式续)
            //   修法: 抽 favoriteBadge view 给 extension, view builder 短化
            if settings.showFavoriteBadge && photo.isFavoriteComputed {
                favoriteBadge
                    .accessibilityHidden(true)  // cell 的 accessibilityLabel 已含 rating
            }

            // V6.310 (P0 大重构收口 — 缩略图接线): showFilename
            //   settings.showFilename=true 时, cell 底部居中显示文件名
            //   跟 macOS Photos 真版一致 (Photos.app 缩略图底部有文件名 caption)
            //   .lineLimit(1) + .truncationMode(.middle) 防超长文件名挤 cell
            if settings.showFilename {
                Text(photo.filename)
                    .font(Typography.caption2)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, Spacing.xs)
                    .padding(.vertical, Spacing.xxs)  // V6.321: 2 字面量 → Spacing.xxs (token 化)
                    .background(
                        Capsule()
                            .fill(.black.opacity(0.55))
                    )
                    .foregroundStyle(.white)
                    .padding(.bottom, Spacing.xs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(maxWidth: .infinity)
        // V6.P1.1 (Phase 1 缩略图打磨, 2026-07-07): 删 .padding(innerCellPadding) = 0
        //   innerCellPadding 4 → 0 后, .padding(0) 0 视觉影响, 删 modifier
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
        // V6.95.53 (V-7 P3 a11y 5): PhotoCellContent cell a11y 收口
        //   cell 含 Image + rating + trash badge + selection ring — VoiceOver 默认每个子 view 单独念
        //   改: .combine — VoiceOver 一次念完整个 cell (filename + rating + state)
        //   .accessibilityLabel: 文件名 + 评分 + 选中态 + 回收站态
        .accessibilityElement(children: .combine)
        .accessibilityLabel(photoA11yLabel)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityHint(Copy.a11yThumbnailCellHint)
        // V6.166.18 (P0 fix): 加 accessibilityIdentifier 给 XCUITest 用
        //   之前 (bug): UI Test 用 app.collectionViews.cells.element(boundBy: 0) 找不到 cell
        //     SwiftUI macOS ScrollView+LazyVStack 不是 collection view, XCUITest collectionViews query 返空
        //   修法: cell 加稳定 identifier, UI Test 改用 descendants(matching: .any)["photoCell"] 找
        //   视觉 0 改, a11y 0 改 (identifier 是 invisible 给 VO)
        .accessibilityIdentifier("photoCell-\(photo.id.uuidString)")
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
            // V6.95.18 (V-5 P2 T10): hover 0.3s 预热大图 — 性能优化, 0 视觉副作用
            //   true 触发 scheduleHoverWarmup, false 取消 (划出不预热)
            //   photo.id 变化 .task(id:) 自动 cancel 旧 task, 不会泄漏
            //   2026-07-07: 用户请求取消 hover 视觉; 这里 .onHover 仍保留给预热, 但 scale/zIndex/shadow/overlay 已不再响应 isHovered
            if hovering {
                Task { await scheduleHoverWarmup() }
            }
        }
        // 2026-07-07: 取消 hover 缩放/上浮 — 用户请求移除 hover 视觉
        //   原 .scaleEffect(isHovered ? 1.04 : 1.0) + .zIndex(isHovered ? 1 : 0) 改为常量
        .scaleEffect(1.0)
        .zIndex(0)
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
        // 2026-07-07: 取消 hover 阴影加深 — 用户请求移除 hover 视觉
        //   原: (isHovered ? Elevation.prominent : Elevation.subtle) — hover 时阴影从 subtle 0.08 提到 prominent 0.16
        //   现在: 恒为 Elevation.subtle — cell 阴影只在选中态走 cellSelectionOverlay, 不再有"被瞄准"提亮
        .shadow(
            color: Elevation.subtle.color,
            radius: Elevation.subtle.radius,
            x: Elevation.subtle.x,
            y: Elevation.subtle.y
        )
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
            // V6.376 (P2 #2 修复 #7): 修复后保留 modelContext 字段 (folder move sites L124/L134 需)
            //   修正 0 closure 路径: rating + tag inline save 修复了 onError + NotificationCenter.post
            //   修正 0 4 层 plumbing: modifier 修正 model 访问, 走 NotificationCenter 信号
            modelContext: modelContext,
            // V6.22.1 (P2 #2): 旋转闭包 — 转发到 CellContextMenuModifier
            //   Cell 自身不持有 model, 走 context 调用 PhotoCellContent → ContentView → model
            //   ContentView 在 cell 上挂 onRotateLeft/Right
            onOpen: onDoubleTap,
            onShowInfo: onShowInfo,
            onDelete: onDelete,
            onRotateLeft: onRotateLeft,
            onRotateRight: onRotateRight,
            onMarkup: onMarkup
        ))
        // V6.38.1 (Phase 1): 删 .confirmationDialog — 删除从右键菜单搬走, 走 ⌘⌫ → model.grid.handleDelete()
        //   不再有 per-cell confirm dialog (Photos.app 范式)
    }
}
