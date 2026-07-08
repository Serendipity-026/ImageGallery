//
//  PhotoThumbnailView+CellView.swift
//  ImageGallery
//
//  V6.137.1: 抽 PhotoCellContent 3 大 view (dragPreview / imageOrPlaceholder / cellSelectionOverlay)
//    + 1 个 view helper (loadedImageView) 到独立 file
//    跟 V6.127.3 +Body / V6.127.1 +Helpers / V6.127.2 +Types 范式一致
//    抽 3 段 view 段 (L228-L298 + L300-L378 + L397-L427, 共 181 行)
//    视觉相关 view 集中: drag preview / image placeholder / 选中视觉 overlay
//    loadedImageView (V5.34 抽, 3 态 placeholder helper) 跟 imageOrPlaceholder 强耦合, 一起抽
//    0 业务改动, PhotoCellContent 公开 API 0 变化
//
//  关联字段:
//    - PhotoCellContent (主 file private struct) — 所有 view 仍属 PhotoCellContent, 跨 file extension
//    - PhotoDragItem / loadedImage (主 file) — view 内部访问
//    - CellSelectionState (Views/Detail/PhotoThumbnailView+Types.swift, V6.127.2 抽) — selectionState
//    - dragCount (主 file, V6.137.2 待抽) — dragPreview 用
//    - ConditionalDraggableModifier (Views/Detail/PhotoThumbnailView+Helpers.swift, V6.127.1 抽)
//      — dragPreview 被它调用 (避免 .draggable 闭包 body 太长 type-check 超时)
//
//  段范围:
//    段 1: L228-L298 (dragPreview, 71 行) — V6.95.16 (V-5 T8) 3-cell stack collage
//    段 2: L300-L378 (imageOrPlaceholder + loadedImageView, 79 行) — V6.22.7 抽 helper 防 type-check timeout
//    段 3: L397-L427 (cellSelectionOverlay, 31 行) — V3.6.51 单一 overlay
//

import Foundation
import SwiftUI

extension PhotoCellContent {
    // V6.22.8: 抽 dragPreview helper — 96pt 缩略图 + 阴影 + accent 描边 (V3.6.42 "被拿起"感)
    //   V3.7.2: 多选时 preview 加 "共 N 张" badge
    //   抽出来给 ConditionalDraggableModifier 用 (避免 .draggable 闭包 body 太长 type-check 超时)
    // V6.95.16 (V-5 T8): dragPreview 多 cell 堆叠 collage — Photos 真版范式
    //   之前: 多选拖拽时 preview 仍是单图 + "共 N 张" badge, 视觉信息弱
    //   现在: 多选时把 preview 改成 3 张 photo icon 堆叠 (后 2 张是 photo placeholder, 视觉锤"多张")
    //        保留 1° 倾斜 + Elevation.dragging 阴影 — Photos 真版 "卡片堆" 视觉
    //   单选维持原状 (1 张图 + 1° 倾斜), 0 视觉回归
    @ViewBuilder
    var dragPreview: some View {
        VStack(spacing: Spacing.xs) {
            ZStack {
                if dragCount > 1 {
                    // V6.95.16 (V-5 T8): 多 cell stack collage — 后 2 张 photo placeholder
                    //   z 轴从下到上: placeholder2 (远, 8° 倾斜) → placeholder1 (中, 4° 倾斜) → 主图 (顶, 0° 倾斜)
                    //   每张 offset (4, 4) 营造"被叠起"感
                    //   保留 Elevation.dragging 阴影 (在主图 zIndex 顶应用, 整 stack 一个阴影)
                    RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius))
                        .fill(Palette.cellBackground)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .overlay(
                            RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius))
                                .strokeBorder(Surface.accentEmphasis, lineWidth: BorderWidth.standard)
                        )
                        .rotationEffect(.degrees(8), anchor: .bottom)
                        .offset(x: 6, y: 6)
                    RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius))
                        .fill(Palette.cellBackground)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .overlay(
                            RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius))
                                .strokeBorder(Surface.accentEmphasis, lineWidth: BorderWidth.standard)
                        )
                        .rotationEffect(.degrees(4), anchor: .bottom)
                        .offset(x: 3, y: 3)
                }
                // 主图 (单选/多选都有) — 带 Elevation.dragging 阴影
                RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius))
                    .fill(Palette.cellBackground)
                    .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                    .shadow(color: Elevation.dragging.color, radius: Elevation.dragging.radius, x: Elevation.dragging.x, y: Elevation.dragging.y)
                    .overlay(
                        RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius))
                            .strokeBorder(Surface.accentEmphasis, lineWidth: BorderWidth.standard)
                    )
                if let nsImage = loadedImage {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .clipShape(RoundedRectangle(cornerRadius: CGFloat(settings.thumbnailCornerRadius)))
                } else {
                    Image(systemName: IconNames.photo)
                        .font(Typography.title)
                        .foregroundStyle(.secondary)
                }
            }
            if dragCount > 1 {
                Text(Copy.thumbnailDragCount(dragCount))
                    .font(Typography.caption2.bold())
                    .padding(.horizontal, Spacing.xsPlus)
                    .padding(.vertical, Spacing.xxs)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .rotationEffect(.degrees(1))
    }

    // V6.22.7: 抽 imageOrPlaceholder helper — VStack + Group + 3-branch if/else 触发 type-check timeout
    //   V6.22.6 + V6.22.7 改动 gesture chain 数量, SwiftUI type-checker 超过 timeout 阈值
    //   拆出来让 PhotoCellContent.body 短一些, type-checker 能算

    // V6.238 A.15 hotfix: 抽 cellBackground helper — imageOrPlaceholder 内部 .background { RoundedRectangle.fill(Surface.elevated).opacity(0) }
    //   触发了 SwiftUI type-checker 退化 (xcodebuild 报 'Failed to produce diagnostic for expression')
    //   跟 V6.22.7 抽 imageOrPlaceholder 防 type-check timeout 范式一致
    //   之前 V6.137.1 抽 imageOrPlaceholder 时没把 .background 一起抽, 现在 cell body (PhotoThumbnailView+Body.swift 257 行) +
    //   imageOrPlaceholder (60 行) 共同触发 timeout, 拆出来让 imageOrPlaceholder 短一些
    var cellBackground: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .fill(Surface.elevated)
            .opacity(0)
    }

    var imageOrPlaceholder: some View {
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
                        // 2026-07-07: 删 cellHoverOverlay — 用户请求取消 hover 视觉 (缩略图放大 + 浅蓝色边框)
                        //   选中态仍走 .overlay(cellSelectionOverlay) — cellSelectionOverlay 完整保留
                        //   hover 状态保留在 .onHover 内 (scheduleHoverWarmup 预热大图, 0 视觉副作用)
                } else if loadFailed {
                    // V6.242 A.19 hotfix: 抽 failurePlaceholder helper (失败态 placeholder 整段)
                    //   之前 L130-150 modifier chain 20+ 触发 SwiftUI type-checker 退化 (xcodebuild 报 'Failed to produce diagnostic')
                    //   跟 V6.22.7 / V6.238 / V6.239 范式续
                    failurePlaceholder
                } else {
                    // V6.444.2 (P1 polish): loading 中不显示 hover overlay
                    //   理由: loadingPlaceholder 是 RoundedRectangle.fill(.quaternary) + shimmer, 已是动态视觉
                    //     加额外 hover fill 会跟 shimmer 视觉打架, 用户感知不到"hover"
                    //   hover scale 1.04 (cell 外层) 仍是 cell 整体反馈, 给用户足够感知
                    //   0 视觉冲突, 0 业务变化
                    loadingPlaceholder
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        // V6.12.7: cell 背景永远透明 (opacity 0), 避免「浅框」幽灵
        // V6.238 A.15 hotfix: 抽 cellBackground helper (见上), 防 type-check timeout
        .background(cellBackground)
    }

    /// V6.242 A.19 hotfix: 抽 failurePlaceholder — 失败态 placeholder 整段 (V6.95.16 V-5 T6 引入)
    ///   之前 inline 在 imageOrPlaceholder L130-150, modifier chain 20+ (RoundedRectangle + .overlay { VStack { Image + Text } } + .foregroundStyle + .contentShape + .onTapGesture + .help + .overlay) 触发 SwiftUI type-checker 退化
    /// V6.247 A.24 hotfix: 抽 failureContent — .overlay { VStack { Image + Text } } view builder 嵌套拆走
    ///   之前 inline 在 failurePlaceholder, 跟外层 RoundedRectangle + .aspectRatio + .foregroundStyle + .contentShape + .onTapGesture + .help + .overlay 共同触发 SwiftUI type-checker 退化
    ///   跟 V6.22.7 / V6.238 / V6.239 / V6.242+243 / V6.244 / V6.245 / V6.246 范式续
    var failureContent: some View {
        VStack(spacing: Spacing.xs) {
            // V6.95.16: isRetrying 时 icon 改 arrow.triangle.2.circlepath
            Image(systemName: isRetrying ? IconNames.arrowTriangle2Circlepath : IconNames.arrowClockwiseCircle)
                .font(Typography.headline)
            // V6.95.33: 11pt → 12pt captionPlus
            Text(Copy.thumbnailRetry)
                .font(Typography.captionPlus)
        }
        .foregroundStyle(.secondary)
    }

    var failurePlaceholder: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .fill(.quaternary)
            .aspectRatio(CGSize(width: aspectRatio, height: 1), contentMode: .fill)
            .overlay(failureContent)
            .contentShape(Rectangle())
            .onTapGesture {
                retryLoad()
            }
            .help(Copy.thumbnailRetryHelp)
            .overlay(cellSelectionOverlay)
    }

    /// V6.242 A.19 hotfix: 抽 loadingPlaceholder — 加载中 shimmer placeholder (跟 failurePlaceholder 配对)
    ///   之前 inline 在 imageOrPlaceholder L152-157, 跟 failurePlaceholder 一起抽, 让 imageOrPlaceholder 短一些
    var loadingPlaceholder: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .fill(.quaternary)
            .aspectRatio(CGSize(width: aspectRatio, height: 1), contentMode: .fill)
            .shimmer()
            .overlay(cellSelectionOverlay)
    }

    // V6.239 A.16 hotfix: 抽 trashAdjustedImage + cellBorderOverlay 2 个 helper
    //   之前 loadedImageView modifier chain 12+ 触发 SwiftUI type-checker 退化 (xcodebuild 报 'Failed to produce diagnostic for expression')
    //   跟 V6.22.7 / V6.238 范式一致 — 抽 view helper 短化嵌套
    //   拆成 3 段: image (loadedImageView 内部) + border (cellBorderOverlay) + trash 调色 (trashAdjustedImage)
    //   拆完 loadedImageView 从 19 行 → 9 行, type-checker 能算

    // V6.247 A.24 hotfix: 删 trashAdjustedImage helper — 之前 (V6.245) 返 AnyView 调在 loadedImageView chain 仍报 'some View to specified type Image'
    //   SwiftUI type-checker 看到 trashAdjustedImage(Image) receiver, 推断成 Image.saturation()/opacity() chain, 内部 if/else 触发 _ConditionalContent 推断错误
    //   修法: trashAdjustedImage 整体删, 改在 loadedImageView 内联 AnyView if/else, SwiftUI 直接看到 AnyView type, 0 嵌套推断

    /// V6.239 A.16 hotfix: 抽 cell border overlay — 单一 RoundedRectangle.stroke
    ///   之前在 loadedImageView 内部 .overlay { RoundedRectangle.stroke(...) }
    ///   view builder 嵌套触发 type-check timeout
    var cellBorderOverlay: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .stroke(Color.primary.opacity(0.15), lineWidth: BorderWidth.selected)
    }

    @ViewBuilder
    func loadedImageView(_ nsImage: NSImage) -> some View {
        // V6.247 A.24 hotfix: 删 trashAdjustedImage helper, 内联 AnyView if/else
        //   V6.245 返 AnyView 调在 Image receiver 上下文, SwiftUI 推断成 Image.saturation()/opacity() chain 仍报 'some View to Image'
        //   内联后 SwiftUI 直接看到 AnyView type, 0 嵌套推断
        let baseImage = Image(nsImage: nsImage)
            .resizable()
            // V5.99: 8pt → 12pt 圆角
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
        // V6.247: trash 调色 + 后续 modifier chain — 全部内联在 @ViewBuilder 函数里, SwiftUI 直接 type-check
        if photo.isInTrash {
            baseImage
                .saturation(0.05)
                .opacity(colorScheme == .dark ? 0.65 : 0.55)
                // V6.246 A.23: Swift 6 显式 CGSize
                .aspectRatio(CGSize(width: aspectRatio, height: 1), contentMode: .fit)
                // V6.12.9/11: 2pt @ 15% opacity 描边
                .overlay(cellBorderOverlay)
                // V5.30: image 加载完淡入
                .transition(.opacity)
                // V6.95.5: 0.1s 字面量 → Animations.fadeIn token
                .animation(Animations.fadeIn, value: loadedImage != nil)
        } else {
            baseImage
                .aspectRatio(CGSize(width: aspectRatio, height: 1), contentMode: .fit)
                .overlay(cellBorderOverlay)
                .transition(.opacity)
                .animation(Animations.fadeIn, value: loadedImage != nil)
        }
    }

    /// V3.6.51: cell 选中视觉的单一 overlay
    @ViewBuilder
    var cellSelectionOverlay: some View {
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
                Image(systemName: IconNames.checkmarkCircleFill)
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

    /// V6.418 (bug fix, 2026-07-05): 收藏心形 badge helper
    ///   之前 inline 在 +Body.swift view builder, modifier chain 12+ 触发 type-check timeout
    ///   修法: 抽 helper 给 +CellView extension, view builder 短化
    ///   范式续: V6.238 / V6.239 / V6.247 / V6.416
    var favoriteBadge: some View {
        HStack(spacing: 1) {
            // V6.448: IconNames.heartFill 已加 (V6.418 时缺, 现在 token 化)
            Image(systemName: IconNames.heartFill)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.pink)
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xxs)
        .background(
            Capsule()
                .fill(.black.opacity(0.55))
        )
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }

    var body: some View { bodyContent }

    // MARK: - V5.19/27/6.12.8/11/6.12.12: 内 cell padding (4pt, Photos 真版)
}
