//
//  DetailBigImageCard.swift
//  ImageGallery
//
//  V6.129 (UI refactor): 从 DetailView.swift 抽 bigImageCard computed view
//    跟 V6.115 R-15a (RatingStarsView / TagChip / FlowLayout) 范式一致
//
//  最大块 (138 行) — 包含:
//    - 3 态布局 (loaded NSImage / loadFailed / loading Shimmer)
//    - async image loading (ImageLoader.loadImageAsync via .task)
//    - 翻页 chevron overlay (left/right)
//    - 底部 position caption (currentIndex / totalCount)
//    - photo.id transition (opacity + .id)
//
//  接收 photo + bigImage/bigImageLoadFailed Binding (供 .task 写回) + 翻页回调 + 状态
//  0 业务逻辑改动
//

import SwiftUI
import AppKit  // NSImage, NSWorkspace
import os  // V4.9.5: Logger.imageIO for async load failure

/// Detail panel big image card: 大图 + 翻页 chevron + 索引 caption
///   之前 DetailView.bigImageCard
internal struct DetailBigImageCard: View {
    let photo: Photo
    @Binding var bigImage: NSImage?
    @Binding var bigImageLoadFailed: Bool
    let onPrev: () -> Void
    let onNext: () -> Void
    let canPrev: Bool
    let canNext: Bool
    let currentIndex: Int
    let totalCount: Int

    var body: some View {
        Group {
            if let nsImage = bigImage {
                // V4.35.0: 加 GeometryReader 读 bigImageCard section 实际尺寸
                //   V4.34.0 失误: image .frame(maxWidth: .infinity) 单方向 fit
                //   image 撑满父 width (detail panel 可见 width ~500pt)
                //   但 detail panel 实际 visible width < 500pt (被 toolbar / status bar 占)
                //   → image 渲染 width > visible width → 右溢出被切
                // V4.35.0 修复: image 用 GeometryReader 读 bigImageCard section 实际尺寸
                //   .frame(maxWidth: cardGeo.size.width, maxHeight: cardGeo.size.height)
                //   + aspectRatio(.fit) 按 min(width, height) 缩放
                //   bigImageCard section 实际 (detail panel 可见 width, 0.60 × visible height)
                //   1080×1503 竖向图: min(width, height) 按 bigImageCard 实际尺寸算
                //   image 不超 detail panel 右边界 + 不拉伸
                GeometryReader { cardGeo in
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: cardGeo.size.width, maxHeight: cardGeo.size.height)
                        .id("bigImage")
                }
            } else if bigImageLoadFailed {
                // V6.54 (design polish): 错误态加 caption + '在 Finder 中显示' button
                //   之前只显示 SF Symbol triangle — 用户看不出'加载失败 vs 文件被删 vs 权限不足'
                //   现在: icon + 1 行 caption ('无法读取文件') + 1 个 button (NSWorkspace.open photo.fileURL.dirname)
                //   Photos 真版 detail panel 错误态: icon + reason + recovery action
                VStack(spacing: Spacing.md) {
                    Image(systemName: IconNames.exclamationmarkTriangle)
                        .font(Typography.emptyStateIcon)
                        .foregroundStyle(.tertiary)
                    Text(Copy.detailLoadFailed)
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        // NSWorkspace.open fileURL.dirname — Finder 显示该目录, 用户可手动检查文件
                        NSWorkspace.shared.open(photo.fileURL.deletingLastPathComponent())
                    } label: {
                        Label(Copy.detailShowInFinder, systemImage: IconNames.folder)
                            .font(Typography.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(Spacing.md)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: Radius.md)
                        .fill(Palette.cellFilled.opacity(0.3))
                )
            } else {
                // V4.9.5: 加载中——Shimmer 占位（V4.4.0 Shimmer 复用）
                // 2026-06-29 polish (BIG-IMAGE-PAGE-AUDIT 问题 6): Shimmer 加载时显示 width × height
                //   之前: Shimmer 加载中无尺寸信息, 用户不知道这张图多大
                //   加载完才显示 1080x1920 (infoCard 里)
                //   现在: Shimmer 同时显示 width × height caption, 跟最终 infoCard 提前对齐
                //   width × height 从 model 拿 (不需要等 image 加载完)
                ZStack {
                    RoundedRectangle(cornerRadius: Radius.md)
                        .fill(Palette.cellFilled)
                        .frame(maxWidth: .infinity)
                        .modifier(Shimmer(duration: 0.9))
                    // V6.333 (perf #2 — Low-quality 占位): 200px cached 缩略图占位 — 命中时显示在 Shimmer 上层
                    if let lowQualityPlaceholder = ThumbnailCache.shared.get(url: photo.fileURL, maxPixelSize: 200) {
                        Image(nsImage: lowQualityPlaceholder)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .blur(radius: 6)  // V6.333: 轻度模糊, 区分 bigImage 锐利
                            .opacity(0.5)      // 暗一档, 跟 Shimmer 区分
                            .allowsHitTesting(false)  // 加载中不响应交互
                    }
                    if photo.width > 0 && photo.height > 0 {
                        Text("\\(photo.width) × \\(photo.height)")
                            .font(Typography.captionMono)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        // V4.25.0: 删 maxHeight 360——大图按 aspectRatio 完整显示
        //   V4.4.0 当时限制 360pt 是 "占 50% 高度"——但 360pt 固定值不随窗口高度变
        //   大图竖向 1080×1621 在 detail panel 280pt 宽度下, height = 420pt——超过 360pt 被裁剪
        //   macOS Photos 实际: 大图按 aspectRatio 完整显示 + 整个 detail panel 滚动
        //   删 maxHeight 限制——大图按 fit 缩放到 detail panel 宽度 + 高度由 aspectRatio 决定
        .frame(maxWidth: .infinity)
        // 2026-06-29 polish (BIG-IMAGE-PAGE-AUDIT 问题 4): 大图左右 8pt 呼吸感
        //   之前: 大图 0 padding 紧贴 detail panel 左边缘, 视觉"挤"
        //   macOS Photos 真版: detail panel 大图左右 8-12pt padding, 留 material 边缘呼吸
        .padding(.horizontal, Spacing.sm)
        // V4.9.5: async 加载——photo.id 变化时自动取消旧任务
        .task(id: photo.id) {
            bigImage = nil
            bigImageLoadFailed = false
            bigImage = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: 2000
            )
            if bigImage == nil {
                bigImageLoadFailed = true
                Logger.imageIO.error("DetailView loadImageAsync failed: \\(photo.fileURL.path, privacy: .public)")
            }
        }
        // V4.17.0: photo 切换时 opacity + scale spring 过渡
        //   旧实现: opacity + scale(0.95) + Animations.bouncy 0.4s spring
        //   抖动感 (用户切换图片感觉"抖"一下) — Photos 真版不缩放
        // 2026-06-29 polish (BIG-IMAGE-PAGE-AUDIT 问题 1):
        //   改纯 .transition(.opacity) + Animations.quick (0.15s easeInOut)
        //   跟 macOS Photos 真版 detail panel 切换一致 — 平滑淡入淡出, 不抖
        .id(photo.id)
        .transition(.opacity)
        .animation(Animations.quick, value: photo.id)
        // macOS Quick Look 风格：大图无边框、无卡片背景
        // 2026-06-29 polish (BIG-IMAGE-PAGE-AUDIT 问题 3): chevron 改 .overlay alignment
        //   之前: HStack { 左chevron + Spacer + 索引 + Spacer + 右chevron } 居中底部
        //   chevron 在大图底部居中两端, 跟大图视觉"不连接" — 用户看不出是翻页
        //   macOS Photos 真版: chevron 贴大图左右边缘, 索引居中底部
        //   现在: 索引保留 .overlay(.bottom) 居中, chevron 改用 .overlay(.leading/.trailing) 贴边
        .overlay(alignment: .leading) {
            DetailNavButton(systemName: IconNames.chevronLeft, help: Copy.detailPrevHelp) {
                onPrev()
            }
            .disabled(!canPrev)
            .opacity(canPrev ? 0.9 : 0.2)
            .padding(.leading, Spacing.sm)
        }
        .overlay(alignment: .trailing) {
            DetailNavButton(systemName: IconNames.chevronRight, help: Copy.detailNextHelp) {
                onNext()
            }
            .disabled(!canNext)
            .opacity(canNext ? 0.9 : 0.2)
            .padding(.trailing, Spacing.sm)
        }
        .overlay(alignment: .bottom) {
            if totalCount > 0 {
                Text(Copy.photoPosition(current: currentIndex, total: totalCount))
                    .font(Typography.captionMono)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xs)
                    // V4.21.0: 撤回 .glassEffect——macOS 26 单 view 视觉副作用
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, Spacing.sm)
            }
        }
    }
}
