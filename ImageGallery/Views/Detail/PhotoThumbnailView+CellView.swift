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
                                .strokeBorder(Surface.accentEmphasis, lineWidth: BorderWidth.standard)
                        )
                        .rotationEffect(.degrees(8), anchor: .bottom)
                        .offset(x: 6, y: 6)
                    RoundedRectangle(cornerRadius: Radius.thumb)
                        .fill(Palette.cellBackground)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.thumb)
                                .strokeBorder(Surface.accentEmphasis, lineWidth: BorderWidth.standard)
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
                            .strokeBorder(Surface.accentEmphasis, lineWidth: BorderWidth.standard)
                    )
                if let nsImage = loadedImage {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: LayoutMetrics.thumbDrag, height: LayoutMetrics.thumbDrag)
                        .clipShape(RoundedRectangle(cornerRadius: Radius.thumb))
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
    private var cellBackground: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .fill(Surface.elevated)
            .opacity(0)
    }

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
                    // V6.242 A.19 hotfix: 抽 failurePlaceholder helper (失败态 placeholder 整段)
                    //   之前 L130-150 modifier chain 20+ 触发 SwiftUI type-checker 退化 (xcodebuild 报 'Failed to produce diagnostic')
                    //   跟 V6.22.7 / V6.238 / V6.239 范式续
                    failurePlaceholder
                } else {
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
    private var failurePlaceholder: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .fill(.quaternary)
            .aspectRatio(aspectRatio, contentMode: .fill)
            .overlay {
                VStack(spacing: Spacing.xs) {
                    // V6.95.16: isRetrying 时 icon 改 arrow.triangle.2.circlepath 视觉提示"在重试"
                    Image(systemName: isRetrying ? IconNames.arrowTriangle2Circlepath : IconNames.arrowClockwiseCircle)
                        .font(Typography.headline)
                    // V6.95.33: 11pt → 12pt captionPlus (跟 V-5 polish 同范式)
                    Text(Copy.thumbnailRetry)
                        .font(Typography.captionPlus)
                }
                .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                retryLoad()
            }
            .help(Copy.thumbnailRetryHelp)
            .overlay(cellSelectionOverlay)
    }

    /// V6.242 A.19 hotfix: 抽 loadingPlaceholder — 加载中 shimmer placeholder (跟 failurePlaceholder 配对)
    ///   之前 inline 在 imageOrPlaceholder L152-157, 跟 failurePlaceholder 一起抽, 让 imageOrPlaceholder 短一些
    private var loadingPlaceholder: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .fill(.quaternary)
            .aspectRatio(aspectRatio, contentMode: .fill)
            .shimmer()
            .overlay(cellSelectionOverlay)
    }

    // V6.239 A.16 hotfix: 抽 trashAdjustedImage + cellBorderOverlay 2 个 helper
    //   之前 loadedImageView modifier chain 12+ 触发 SwiftUI type-checker 退化 (xcodebuild 报 'Failed to produce diagnostic for expression')
    //   跟 V6.22.7 / V6.238 范式一致 — 抽 view helper 短化嵌套
    //   拆成 3 段: image (loadedImageView 内部) + border (cellBorderOverlay) + trash 调色 (trashAdjustedImage)
    //   拆完 loadedImageView 从 19 行 → 9 行, type-checker 能算

    /// V6.244 A.21 hotfix: 拆 trashAdjustedImage 2 独立 helper, 避开 @ViewBuilder if/else 推断的 _ConditionalContent
    ///   V6.239 + V6.243 范式 (return type AnyView 抹平 + let img 显式 type) 都解不了, 因为 trashAdjustedImage 内部 if/else 推断的 _ConditionalContent<ModifiedImage, Image> 嵌套到 loadedImageView 触发 timeout
    ///   V6.244 拆 2 helper (trashDimmedImage / normalImage), loadedImageView 用三元选择, type-checker 0 嵌套
    ///   photo.isInTrash 是 simple Bool, 性能 0 开销 (单 cell 渲染, Bool 一次比较)
    // V6.244 A.21 hotfix: trashDimmedImage return Image (跟 normalImage type 一致, 三元可编译)
    //   不用 @ViewBuilder / some View (那种 if/else _ConditionalContent 嵌套回 timeout)
    private func trashDimmedImage(_ image: Image) -> Image {
        image
            .saturation(0.05)
            .opacity(colorScheme == .dark ? 0.65 : 0.55)
    }

    /// V6.244 A.21 hotfix: 拆 trashAdjustedImage 2 独立 helper, 跟 trashDimmedImage 配对
    ///   正常态直接返原 image (无 modifier), type-checker 0 复杂度
    private func normalImage(_ image: Image) -> Image {
        image
    }

    /// V6.239 A.16 hotfix: 抽 cell border overlay — 单一 RoundedRectangle.stroke
    ///   之前在 loadedImageView 内部 .overlay { RoundedRectangle.stroke(...) }
    ///   view builder 嵌套触发 type-check timeout
    private var cellBorderOverlay: some View {
        RoundedRectangle(cornerRadius: Radius.lg)
            .stroke(Color.primary.opacity(0.15), lineWidth: BorderWidth.selected)
    }

    @ViewBuilder
    private func loadedImageView(_ nsImage: NSImage) -> some View {
        // V6.244 A.21 hotfix: 三元 trashDimmedImage / normalImage (V6.239 if/else 拆 2 helper 后的范式)
        //   之前 V6.239 trashAdjustedImage(img) 内部 @ViewBuilder if/else 推断 _ConditionalContent, 嵌套到 loadedImageView 触发 timeout
        //   拆 2 helper 后, type-checker 直接看到 .saturation/.opacity 在 trashDimmedImage 内部, 0 嵌套
        let baseImage: Image = Image(nsImage: nsImage)
            .resizable()
            .aspectRatio(aspectRatio, contentMode: .fit)
            // V5.99: 8pt → 12pt 圆角
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg))
        let styled: Image = photo.isInTrash ? trashDimmedImage(baseImage) : normalImage(baseImage)
        styled
            // V6.12.9/11: 2pt @ 15% opacity 描边
            .overlay(cellBorderOverlay)
            // V5.30: image 加载完淡入
            .transition(.opacity)
            // V6.95.5 (visual V-3 P2-5): 0.1s 字面量 → Animations.fadeIn token
            //   收口 4 个 Animations 字面量之一 (其他 3 处是 ThumbnailEffects shimmer / DetailPane 注释 / NSView CAMediaTimingFunction — 跟 Animations 体系无关)
            .animation(Animations.fadeIn, value: loadedImage != nil)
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

    var body: some View { bodyContent }

    // MARK: - V5.19/27/6.12.8/11/6.12.12: 内 cell padding (4pt, Photos 真版)
}
