//
//  ImmersivePhotoView+Body.swift
//  ImageGallery
//
//  V6.152.1: 抽 ImmersivePhotoView var imageArea 主体 (252 行) → 改名 bodyContent, 跨 file extension
//    跟 V6.127 PhotoCellContent+Body 范式一致
//    var bodyContent (L34-L285, 252 行):
//      - ZStack 起点: Color(NSColor.windowBackgroundColor) 背景 (4 行)
//      - if let photo = currentPhoto 三分支 (195 行):
//        - 失败态: retry button + Finder button
//        - 已加载: Image + MagnificationGesture + DragGesture
//        - 加载中: ProgressView + filename + 32% 浮岛
//      - ZStack modifier 链 (53 行): .task / .onChange / .onTapGesture / .gesture / .simultaneousGesture / .animation / .help / .onAppear
//    之前在 ImmersivePhotoView+ImageArea.swift (主 file, 285 行, 1 个巨型 var imageArea)
//    抽出理由: 1 个 252 行巨型 computed var 跨 file 抽 — 跟 V6.127 PhotoCellContent+Body 范式一致
//      主 file 留 1-line wrapper { bodyContent } (跟 V6.127 范式平行)
//      改命名: var imageArea → bodyContent (V6.127 范式一致性)
//    范式: extension 跨 file 抽 computed var (跟 V6.127 范式一致)
//    0 业务改动, bodyContent 跨 file 可见
//
//  关联字段:
//    - ImmersivePhotoView struct (主 file) — stored property + @State + @Environment 全部留主 file
//    - WindowModeMetrics (Design tokens) — viewerImagePadding / retryButtonHeight
//    - Typography (Design tokens) — body / chromeFileName / chromeIndex
//    - Spacing (Design tokens) — md
//    - Animations (Design tokens) — standard
//    - NSApp / NSWorkspace (AppKit) — applicationIconImage / activateFileViewerSelecting
//    - ImageLoader (Utility) — loadImageWithProgress
//    - MarkupService (Models) — compose baseImage + markupData
//    - LoadTaskKey (主 file struct) — .task(id:) 重跑触发
//    - Copy.immersiveRevealInFinder (i18n) — "在 Finder 中显示"
//    - Copy.immersiveLoading (i18n) — "加载中" 状态
//

import SwiftUI
import AppKit

extension ImmersivePhotoView {
    var bodyContent: some View {
        ZStack {
            // V6.95.34 (批 1 P0-1): 改回 Color(NSColor.windowBackgroundColor) 跟系统 dark/light 联动
            //   V6.95.6 改回 Color.black — 当时基于 ".preferredColorScheme(.dark) 强制暗" 判断
            //   实际 Photos.app Sonoma+ 真版 immersive: 即使强制暗色, 背景也用 system vibrancy material
            //   (NSColor.windowBackgroundColor) 而非纯黑, 跟 system 控制/侧栏保持材料语言一致
            //   Color.black 让大图与浮层割裂, 浮层像"贴图"而非"系统组件"
            //   保留 .preferredColorScheme(.dark) — 防止 light 模式下浮层/大图过亮
            // 1. 背景: system window background (深色 scheme 下接近黑, 跟 system 联动)
            Color(NSColor.windowBackgroundColor)
                .ignoresSafeArea()

            // 2. 大图（居中）
            // V4.38.0: async 加载——loadedImage 优先；加载中/失败时显示 fallback
            // V6.67 (Q4): SwiftUI ViewBuilder 不支持 guard let early return — 嵌套 if let 是 idiomatic.
            //   跳过本处, Photos 真版 ImmersivePhotoView 同模式.
            // V6.95.36 (批 3 P3-2): 不支持格式检测 — 视频 / RAW 等不在 supportedImageExtensions 中
            //   之前: 统一走 ImageLoader, 失败后显示 "加载失败 + retry" — 用户不知道为啥失败
            //   现在: 检测到不支持格式时直接显示专属错误 (列支持格式), 跟通用加载失败区分
            //   实现: photo 拿到后内层 if-else 分支, isUnsupportedFormat 时显示专属 view
            if let photo = currentPhoto {
                if photo.isUnsupportedFormat {
                    // 不支持格式专属 view — 列支持格式, 不带 retry (重试也没用)
                    //   icon: doc.badge.ellipsis (比 exclamationmark.triangle 更准确表达"格式问题")
                    VStack(spacing: Spacing.md) {
                        Image(systemName: IconNames.docBadgeEllipsis)
                            .font(Typography.emptyStateIconLarge)
                            .foregroundStyle(.white.opacity(0.7))
                        Text(Copy.immersiveUnsupportedFormatTitle)
                            .foregroundStyle(.white.opacity(0.7))
                            .font(Typography.headline)
                        Text(photo.filename)
                            .foregroundStyle(.white.opacity(0.5))
                            .font(Typography.caption)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(Copy.immersiveSupportedFormats)
                            .foregroundStyle(.white.opacity(0.5))
                            .font(Typography.caption)
                            .multilineTextAlignment(.center)
                        // 在 Finder 中显示 — 让用户能找到文件, 自行转格式
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                        } label: {
                            Label(Copy.immersiveRevealInFinder, systemImage: IconNames.folder)
                                .font(Typography.body.weight(.medium))
                                .padding(.horizontal, Spacing.md)
                                .frame(height: WindowModeMetrics.retryButtonHeight)
                        }
                        .buttonStyle(.bordered)
                        .tint(.white.opacity(0.15))
                        .foregroundStyle(.white)
                    }
                    .padding(WindowModeMetrics.viewerImagePadding)
                } else if let nsImage = loadedImage {
                    // V6.94.1: 用 MarkupService.compose 把原图 + markupData 合成为 displayImage
                    //   之前 loadedImage 是 raw 原图, markup 标注在 immersive view 不可见 — UX bug
                    //   现在 compose 后 markup 可见, 跟 Photos 真版 immersive view 标注一致
                    //   markupData 为 nil 时 compose 直接返回原图 (no-op)
                    let displayImage = MarkupService.compose(baseImage: nsImage, markupData: photo.markupData)
                    // V6.95.11 (V-4 P2 T10): 大图缩放/平移 — Photos.app 真版交互
                    //   渲染链: Image.aspectRatio(.fit).frame.max + .scaleEffect(zoomScale).offset(panOffset)
                    //   zoomScale = 1.0 时无视觉变化, 跟原来 fit 行为一致
                    //   zoomScale > 1 时 scale + pan, 用户可拖到看细节
                    Image(nsImage: displayImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        // V6.10: 用 WindowModeMetrics.viewerImagePadding 替 hardcode 40
                        //   DesignTokens.swift:423 已定义同名 token, 本处旁路
                        .padding(WindowModeMetrics.viewerImagePadding)
                        .scaleEffect(zoomScale, anchor: .center)
                        .offset(panOffset)
                        .animation(Animations.standard, value: zoomScale)
                        .animation(Animations.standard, value: panOffset)
                        // 双击切 fit ↔ 2x — Photos 真版行为
                        .onTapGesture(count: 2) {
                            handleDoubleTap()
                        }
                        // 捏合缩放 (MagnificationGesture)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    // value 是 start 起的累积倍率, 乘 lastZoomScale 得新 scale
                                    // 2026-06-29 fix (logic bug 3): 下限 0.5 → 1.0
                                    //   0.5x 比 fit 还小, 图缩到比窗口小, 视觉怪
                                    //   Photos 真版: 1x 是 fit 下限 (无 0.5x)
                                    let newScale = lastZoomScale * value
                                    zoomScale = min(max(newScale, 1.0), 8.0)  // 1x-8x (Photos 真版)
                                }
                                .onEnded { _ in
                                    lastZoomScale = zoomScale
                                    // 缩回 1.0 时清 pan, 居中回到 fit
                                    if zoomScale <= 1.01 {
                                        withAnimation(Animations.standard) {
                                            zoomScale = 1.0
                                            panOffset = .zero
                                            lastZoomScale = 1.0
                                        }
                                    }
                                }
                        )
                        // 缩放状态 pan 拖动 — 仅 zoomScale > 1 时启用, 跟 chrome 翻页手势互斥
                        .simultaneousGesture(
                            DragGesture()
                                .onChanged { value in
                                    guard isZoomed else { return }
                                    panOffset = value.translation
                                }
                                .onEnded { _ in
                                    // 边界: 缩放时 pan 不能超过 image 边缘 (这里简单不限, 由 SwiftUI clip)
                                }
                        )
                } else if loadFailed {
                    // V6.95.1 follow-up-5: 加载失败 → 静态 fallback + retry 按钮
                    //   之前: 仅静态 fallback (icon + 文件名), 用户无法重试, 必须退出再进
                    //   现在: 加 retry 按钮 — 点击后 loadFailed=false, .task(id:) 自动重跑
                    // V6.95.8 (V-5 T6): VStack spacing Spacing.lg (16pt) → Spacing.md (12pt)
                //   上下 chrome 浮岛间距收紧 — Photos 真版 immersive chrome 间距 12pt
                //   16pt 偏松, 两个 pill 之间留白过大
                VStack(spacing: Spacing.md) {
                        Image(systemName: IconNames.exclamationmarkTriangle)
                            .font(Typography.emptyStateIconLarge)
                            .foregroundStyle(.white.opacity(0.7))
                        Text(Copy.immersiveLoadFailedSubtitle)
                            .foregroundStyle(.white.opacity(0.7))
                            .font(Typography.headline)
                        Text(photo.filename)
                            .foregroundStyle(.white.opacity(0.5))
                            .font(Typography.caption)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        HStack(spacing: Spacing.md) {
                            // 2026-06-29 fix (logic bug 1): retry 同时自增 retryNonce
                            //   task(id: photo.id, retryNonce) 组合监听 → task 取消重跑
                            //   修前: loadFailed = false 单独, .task 不重跑, retry 死按钮
                            Button {
                                loadFailed = false
                                loadedImage = nil  // 立即清空旧图, 跟 onChange 行为一致
                                loadProgress = 0
                                retryNonce &+= 1
                            } label: {
                                Label(Copy.immersiveRetry, systemImage: IconNames.arrowClockwise)
                                    .font(Typography.body.weight(.medium))
                                    .padding(.horizontal, Spacing.md)
                                    .frame(height: WindowModeMetrics.retryButtonHeight)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.white.opacity(0.15))
                            .foregroundStyle(.white)

                            // V6.95.35 (批 2 P1-6): "在 Finder 中显示" 按钮
                            //   评审计指出: 加载失败时缺 fallback — 用户想看文件是否还存在
                            //   NSWorkspace.activateFileViewerSelecting 触发 Finder 选中文件
                            //   不打开文件本身, 不冲突 retry 流程
                            Button {
                                NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                            } label: {
                                Label(Copy.immersiveRevealInFinder, systemImage: IconNames.folder)
                                    .font(Typography.body.weight(.medium))
                                    .padding(.horizontal, Spacing.md)
                                    .frame(height: WindowModeMetrics.retryButtonHeight)
                            }
                            .buttonStyle(.bordered)
                            .tint(.white.opacity(0.15))
                            .foregroundStyle(.white)
                        }
                    }  // 关闭外层 VStack (V6.95.35 批 2 P1-6 加 Finder 按钮后 VStack 关括号)
                    .padding(WindowModeMetrics.viewerImagePadding)
                } else {
                    // V6.95.1 follow-up-12 P2-3: 加载中 → Photos 风格 (centered spinner + 文件名, 替代全图 shimmer)
                    //   之前全图 shimmer 在大图上下文下看着"很乱", 跟 PhotoThumbnailView 小图一致但不适合沉浸式
                    //   现在: 居中 ProgressView (大尺寸) + 文件名 dim, 跟 macOS Photos 加载态一致
                    // V6.95.8 (V-5 T6): VStack spacing Spacing.lg (16pt) → Spacing.md (12pt)
                //   上下 chrome 浮岛间距收紧 — Photos 真版 immersive chrome 间距 12pt
                //   16pt 偏松, 两个 pill 之间留白过大
                // V6.95.36 (批 3 P3-1): 加 loadProgress 文字浮岛 "32%"
                //   loadProgress = 0 时不显示 (启动瞬间避免 0% 闪烁)
                //   loadProgress > 0 且 < 1.0 时显示百分比, 让用户知道加载在推进
                    // V6.333 (perf #2 — Low-quality 占位): 加载中显示 cached 200px 缩略图占位 (大图渐进式)
                    //   之前: 加载中仅 spinner + 文件名, 大图 4k 解码 1-2s 用户看空白
                    //   现在: 先查 ThumbnailCache.shared.get(url, 200), 命中立即显示低 quality 缩略图占位
                    //     加载完 loadedImage 覆盖, 视觉连贯 (模糊 → 清晰)
                    //   跟 macOS Photos 真版 immersive 渐进式加载范式一致 (Photos 同样先 blur placeholder)
                    //   ThumbnailCache 200px key 在 V6.95.53 invalidate 列表, 命中走 LRU
                    ZStack {
                        if let lowQualityPlaceholder = ThumbnailCache.shared.get(url: photo.fileURL, maxPixelSize: 200) {
                            Image(nsImage: lowQualityPlaceholder)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .blur(radius: 8)  // V6.333: 占位轻度模糊, 区分 loadedImage 锐利
                                .opacity(0.6)      // 暗一档, 跟 loadedImage 100% 区分
                        }
                        VStack(spacing: Spacing.md) {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .controlSize(.large)
                                .tint(.white.opacity(0.6))
                            Text(photo.filename)
                                .foregroundStyle(.white.opacity(0.5))
                                .font(Typography.chromeFileName)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if loadProgress > 0 && loadProgress < 1.0 {
                                Text("\(Int(loadProgress * 100))%")
                                    .font(Typography.chromeIndex)
                                    .foregroundStyle(.white.opacity(0.6))
                                    .monospacedDigit()
                            }
                        }
                        .padding(WindowModeMetrics.viewerImagePadding)
                    }
                }
            }

            // V6.95.1 follow-up-5: top/bottom chrome 移除外层 imageArea, 改挂到 body ZStack 顶层
            //   原因: 浮层 (overlay) 需要 chrome 也参与对齐 — 都用 .frame(maxWidth:.infinity) + 居中 VStack
            //   imageArea 现在只负责: 黑色背景 + 大图 (含 loading/loaded/failed 三态)
        }
        // V4.38.0: 异步大图加载——currentPhoto 变化时自动取消旧 task
        //   maxPixelSize 4000（全屏大图）——后台线程解码不阻塞 UI
        // V6.95.1: focusable / onKeyPress / onTapGesture 移到外层 HStack (统一管理)
        // V6.95.11 (V-4 P2 T10): currentPhoto 切换时重置缩放/平移状态
        //   翻图后大图回到 fit 状态, 避免上张图缩放遗留
        .onChange(of: currentPhoto?.id) { _, _ in
            withAnimation(Animations.standard) {
                zoomScale = 1.0
                panOffset = .zero
                lastZoomScale = 1.0
            }
            // V6.95.40 (comprehensive audit C.2 风险 1): 翻图时显式清空 loadedImage
            //   之前: 旧 NSImage (4000px ~48MB) 留到新图加载完才被 ARC 释放
            //   快速翻图时 2-3 张大图同时在 memory → 峰值 96-144MB
            //   修复: currentPhoto 切换时立即 loadedImage = nil, 旧图立即释放
            //   新图加载期间显示 loading spinner (跟 Photos 真版 + macOS Preview 一致)
            //   loadProgress 也重置为 0, 避免旧进度数字短暂显示
            loadedImage = nil
            loadProgress = 0
        }

        // V6.95.36 (批 3 P3-1): 阶段式加载 + 进度更新
        //   之前: 一行 await ImageLoader.loadImageAsync, 用户看不到进度, 4k 大图卡 1-2s 时空 spinner
        //   现在: 拆 3 阶段更新 loadProgress (0.1 → 0.4 → 0.8 → 1.0), UI 浮岛显示 "32%"
        //   仍用 ImageLoader (不动公共 API), 改用 loadImageWithProgress 私有分步版本
        // 2026-06-29 fix (logic bug 1): .task 监听 retryNonce — retry 触发重跑
        .task(id: LoadTaskKey(photoID: currentPhoto?.id, retryNonce: retryNonce)) {
            guard let photo = currentPhoto else {
                loadedImage = nil
                loadProgress = 0
                return
            }
            loadFailed = false
            loadProgress = 0.1  // 启动
            let (img, succeeded) = await loadImageWithProgress(
                at: photo.fileURL,
                maxPixelSize: 4000,
                onProgress: { p in loadProgress = p }
            )
            if !succeeded {
                loadFailed = true
            } else {
                loadedImage = img
                loadProgress = 1.0
            }
        }
    }
}
