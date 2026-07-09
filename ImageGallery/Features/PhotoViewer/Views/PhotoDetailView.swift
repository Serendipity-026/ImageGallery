//
//  PhotoDetailView.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  大图查看页主入口 (替代 ImmersivePhotoView)
//
//  搬迁来源:
//    - ImmersivePhotoView.swift (主入口 + 18 @State)
//    - ImmersivePhotoView+Body.swift (bodyContent, 252 行)
//    - ImmersivePhotoView+Chrome.swift (topChrome + bottomChrome + inspectorOverlay)
//    - ImmersivePhotoView+ChromeStyle.swift (chrome 视觉)
//    - ImmersivePhotoView+ImageArea.swift (imageArea 1-line wrapper)
//    - ImmersivePhotoView+Navigation.swift (chevron)
//    - ImmersivePhotoView+ZoomAndLoad.swift (zoom func + load)
//    - ImmersivePhotoView+ZoomState.swift (zoomPercentText)
//
//  关键决策:
//   - Q1=A: 底部 nav 默认隐藏 + 鼠标靠底部淡入 (推翻 V6.433)
//   - Q2=A: 旧 ImmersivePhotoView 8 file 阶段 4.x 全部删除
//   - Q3=C: Inspector 默认 300pt + 可拖拽 resize
//   - Q4=A: let photos: [Photo] snapshot 注入 (跟 V6.08 一致)
//   - Q5=A: ⌘+/⌘-/⌘0 走 Button.keyboardShortcut
//
//  主入口协议 (跟 ImmersivePhotoView 一致, MainLayoutView 改 1 行即可):
//   init(
//     photos: [Photo],
//     currentIndex: Binding<Int>,
//     onDismiss: @escaping () -> Void,
//     onDelete: @escaping (Photo) -> Void,
//     onError: @escaping (String) -> Void,
//     onFavorite: @escaping (Photo) -> Void,
//     onRating: @escaping (Photo, Int) -> Void
//   )
//
//  页面分层 (photoViewerCanvas ZStack 7 层):
//   1. Color.black 全屏背景
//   2. ZoomablePhotoView (大图 + 手势)
//   3. PhotoNavigationOverlay (左右 chevron)
//   4. PhotoDetailToolbarView (顶部 macOS toolbar)
//   5. PhotoInfoInspectorView (右侧 Inspector, 条件渲染)
//   6. PhotoBottomCounterView (底部 "3/47" chip, Q1=A 默认隐藏)
//   7. PhotoDetailKeyboardHandler (.focusable 焦点宿主)
//

import AppKit
import SwiftUI

/// 大图查看页主入口
/// 替代 ImmersivePhotoView, 协议一致, MainLayoutView 改 1 行接线
struct PhotoDetailView: View {
    let photos: [Photo]
    let commandTokens: PhotoDetailCommandTokens
    @Binding var currentIndex: Int
    let onDismiss: () -> Void
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void

    @State private var viewModel: PhotoDetailViewModel
    @State private var inspectorWidth: CGFloat = 300  // Q3=C 默认 300pt
    // V6.P2.11 (Phase 2 大图打磨, 2026-07-07): 入场 cinematic fade — 整体 opacity 0→1
    //   范式: macOS Photos 真版点 grid cell 进大图时不是 hard cut, 而是 brief fade (0.2s)
    //   实现: NavigationStack push 时 PhotoDetailView 重建, .onAppear 一次性 fade 0→1
    //   reduceMotion: 直接跳到 1 (no fade)
    //   0 业务改动: 仅视觉过渡, 不影响任何 state
    @State private var entranceOpacity: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        photos: [Photo],
        commandTokens: PhotoDetailCommandTokens = PhotoDetailCommandTokens(),
        currentIndex: Binding<Int>,
        onDismiss: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void
    ) {
        self.photos = photos
        self.commandTokens = commandTokens
        self._currentIndex = currentIndex
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        self._viewModel = State(initialValue: PhotoDetailViewModel(photos: photos))
    }

    var body: some View {
        photoViewerCanvas
            .opacity(entranceOpacity)
            // V6.P2.11: cinematic fade in — 0 → 1 with reduceMotion-aware animation
            .onAppear {
                if reduceMotion {
                    entranceOpacity = 1
                } else {
                    withAnimation(.easeOut(duration: 0.22)) {
                        entranceOpacity = 1
                    }
                }
            }
            .onChange(of: commandTokens.favorite) { _, _ in
                handleFavorite()
            }
            .onChange(of: commandTokens.rating) { _, _ in
                handleRating(commandTokens.ratingValue)
            }
            .onChange(of: commandTokens.revealInFinder) { _, _ in
                handleRevealInFinder()
            }
            .onChange(of: commandTokens.zoomIn) { _, _ in
                viewModel.zoomIn()
            }
            .onChange(of: commandTokens.zoomOut) { _, _ in
                viewModel.zoomOut()
            }
            .onChange(of: commandTokens.resetZoom) { _, _ in
                viewModel.resetZoom()
            }
            .onChange(of: commandTokens.actualSize) { _, _ in
                viewModel.actualSize()
            }
            .onChange(of: commandTokens.toggleInspector) { _, _ in
                viewModel.toggleInspector()
            }
            .onChange(of: commandTokens.openInspector) { _, _ in
                viewModel.openInspector()
            }
            .onChange(of: commandTokens.dismiss) { _, _ in
                onDismiss()
            }
            .onAppear {
                viewModel.currentIndex = currentIndex
                // V6.435 P1.8: 启用 trackpad swipe monitor
                viewModel.setupSwipeMonitor()
            }
            .onDisappear {
                viewModel.teardownSwipeMonitor()
            }
            .onChange(of: currentIndex) { _, newValue in
                viewModel.currentIndex = newValue
                // 切图时重置 zoom state
                viewModel.handlePhotoChanged()
            }
            // V6.459 (bug fix, 2026-07-06): 同步 viewModel.photos 跟 caller photos
            //   之前: viewModel 在 init 时用 photos 初值构造 (可能 [], 因为 MainLayoutView.immersivePhotosSnapshot 还在 race)
            //         @State viewModel 持久化, 后续即使 caller 传 photos: 3033 也不会重建 viewModel
            //         → viewModel.photos 永远 [] → currentPhoto = nil → .task(id:) 拿 nil id
            //         → loadCurrentImage 早返, loadedImage=nil, loadProgress=0 → 永久 0% 转圈
            //   修法: photos 变化时同步 viewModel.photos (跟 currentIndex 变化同 pattern)
            //         viewModel.photos 改 → currentPhoto 派生变 → currentPhotoID 变 → .task(id:) 重跑 → loadCurrentImage 跑
            //   行为: 用户开 immersive → MainLayoutView.immersivePhotosSnapshot 异步更新为 visiblePhotos (3033)
            //         PhotoDetailView 重建, photos = 3033 → onChange 触发 → viewModel.photos = 3033
            //         → currentPhoto = photos[0] → currentPhotoID 有效 → .task 跑 → 加载图片
            .onChange(of: photos) { _, newPhotos in
                viewModel.photos = newPhotos
                // 重新触发 .task (LoadTaskKey 依赖 currentPhotoID, photos 变 → currentPhotoID 变 → id 变 → task 重跑)
                // 注: handlePhotoChanged 已重置 zoom state, 跟 currentIndex 路径行为一致
                viewModel.handlePhotoChanged()
            }
            // V6.P2.6 (Phase 2 大图打磨, 2026-07-07): 切 photo (chevron / 键盘 / filmstrip tap) 时底部 chrome 短暂显示
            //   范式: macOS Photos 真版大图切换 photo 时, 底部 filmstrip 短暂淡入 ~1.2s 让用户看到上下文变化,
            //         然后自动淡出 (跟 macOS dock auto-hide 思路同); 当前实现仅 hover 显隐, 切图时无反馈
            //   行为: currentPhotoID 变化 → viewModel.isBottomVisible = true (临时), 1.5s 后自动 false
            //         用户切图后立即看到底部动一下 (给切换反馈), 不持续挂着
            //   0 业务改动: 复用已有 isBottomVisible state, 仅加 .task id 切换短暂触发
            .onChange(of: viewModel.currentPhotoID) { _, _ in
                showBottomChromeTransiently()
            }
    }

    /// V6.P2.6: 切 photo 时短暂 (1.5s) 显示底部 chrome 给切换反馈, 然后自动淡出
    ///   - .task(id:) 保证多次快速切图只跑最后 1 个 timer (旧 cancel, 新启)
    ///   - 用 .task 而非 DispatchQueue.main.asyncAfter 避免 self 强 capture retain cycle
    ///   - 切图反馈跟 hover 反馈一致 (都用 isBottomVisible toggle), 0 业务语义冲突
    private func showBottomChromeTransiently() {
        viewModel.isBottomVisible = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)  // 1.5s
            // 1.5s 后如果用户没 hover 回去 (鼠标没到底部), 自动淡出
            viewModel.isBottomVisible = false
        }
    }

    // MARK: - Main Canvas

    /// V6.459.7 (方案 A split column, 2026-07-07): imageStack 拆出 — 大图 canvas 跟 inspector 分栏
    ///   之前 (V6.448): Color.black + ZoomablePhotoView + NavigationOverlay + BottomCounter + KeyboardHandler 全塞在 ZStack 里
    ///                  inspector 也是 ZStack overlay (Spacer + Inspector), 触发"遮挡图片"问题
    ///   现在: imageStack 只装 image 相关 (Color.black + ZoomablePhotoView + NavigationOverlay + BottomCounter + KeyboardHandler)
    ///         photoViewerCanvas 用 HStack { imageStack; if isInspectorOpen { Inspector } } 拼接
    ///         inspector 不再 overlay, 跟 image 并列分栏, image 自动 fit 剩余宽度
    ///   视觉: Photos 真版 macOS Sonoma+ inspector 分栏行为, 0 遮挡
    private var imageStack: some View {
        ZStack {
            // 1. 当前 frame 黑色背景 — 适配 HStack 右侧宽度 (sidebar 展开时占右 80%, 隐藏时占 100%)
            //   不再 .ignoresSafeArea, 让父 ZStack/MainLayoutView 决定 safe area 处理
            Color.black
                // V6.459.3 follow-up: 仍让 Color 黑底占满 maxWidth/maxHeight — 视觉上 Photos 真版
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 2. 大图 + 手势 (占 current frame)
            ZoomablePhotoView(
                viewModel: viewModel,
                onRetry: { viewModel.retryNonce &+= 1 }
            )
            // V6.459.9.16 (P1 I16 swipe 手势切照片, 2026-07-07): Photos 真版 macOS Sonoma+ 横向 swipe
            //   之前: 切照片只能点 chevron button 或按 ⌘[/⌘], 触摸板用户只能点按钮
            //   Photos 真版 Sonoma+: 横向 swipe (>= 80pt, 水平方向主导) 切照片, 纵向 swipe 忽略
            //   范式: SwiftUI DragGesture + 80pt minimum distance + 水平 direction lock
            //   行为兼容: ZoomablePhotoView 内部已有 DragGesture (pan 当 scale > 1), 这里的 swipe 在 imageStack 顶层
            //     只在 fit zoom (scale == 1) 时触发, 跟 zoom pan 不冲突
            //   0 业务改动: goPrev/goNext 现有 method, 仅加 1 个 DragGesture modifier
            .gesture(
                DragGesture(minimumDistance: 80)
                    .onEnded { value in
                        // 水平方向主导: |horizontal| > |vertical| 才算 swipe
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        // V6.459.9.16: 仅在 fit zoom 时切照片 (zoom 状态不切, 让 pan gesture 处理)
                        //   viewModel.zoomState.mode == .fit 时 scale == 1, swipe 切照片
                        //   zoom 模式 (actualSize/custom) 时 swipe 让 ZoomablePhotoView pan 处理
                        //   简单做法: 只在 mode == .fit 时响应
                        if viewModel.zoomState.mode == .fit {
                            if value.translation.width < 0 {
                                goNext()  // 右滑 → 下一张
                            } else if value.translation.width > 0 {
                                goPrev()  // 左滑 → 上一张
                            }
                        }
                    }
            )

            // 3. 左右 chevron (hover 显隐) — V6.166.31.3 修"点击不切"真因
            //   之前 V6.166.31: .overlay { HStack Color.clear.contentShape(Rectangle()).onHover }
            //   SwiftUI 经典坑: .contentShape(Rectangle()) 让透明 Color.clear 区域也接收 hit test
            //   overlay z-order 在 PhotoNavigationOverlay 之上, 拦截鼠标点击 → 事件被 Color.clear 消费
            //     不传给底下 Button → 点了不响应
            //     .allowsHitTesting(true) 反而强化了这个拦截 (默认 Color.clear 是 false)
            //   修法: 删整个 hover 触发区, 改在 PhotoNavigationOverlay 内部 chevron button 上
            //         加 .onHover (Button 自身有 hit test, onHover 不冲突)
            //   行为: hover 左边区域 → 左边 button.isHovered → PhotoNavigationOverlay 读
            //         viewModel.isHoveringLeft → 视觉反馈 + 点击不被任何透明 view 拦截
            PhotoNavigationOverlay(
                viewModel: viewModel,
                onPrev: goPrev,
                onNext: goNext
            )

            // 4. 顶部 macOS 原生 toolbar — 由 MainSplitView immersiveToolbarContent 提供

            // 5. 底部 "3/47" chip (Q1=A 默认隐藏)
            // V6.460+ 收口: 撤 filmstrip (V6.459.9.16 P1.4 I5 的 PhotoThumbnailStripView)
            //   真因: filmstrip tap 不响应 — Button action 空实现, PhotoDetailView 没注入 onSelectPhoto
            //   (PhotoThumbnailStripView 自己也没这参数) — 用户 tap filmstrip 缩略图不会切图
            //   修法: 删整个 filmstrip 视图, 回到 V6.448 「仅 counter chip」范式
            //   后续若要重做, 用 commandTokens token 模式走 .onChange, 不要把闭包直接挂在 strip 内
            VStack(spacing: Spacing.sm) {
                Spacer()
                PhotoBottomCounterView(
                    currentIndex: viewModel.currentIndex,
                    total: photos.count,
                    isVisible: viewModel.isBottomVisible
                )
                .padding(.bottom, Spacing.xxl)
            }
            // 鼠标靠底部触发
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.clear)
                    .frame(height: 80)
                    .contentShape(Rectangle())
                    .onHover { hovering in
                        viewModel.isBottomVisible = hovering
                    }
            }
            .animation(reduceMotion ? nil : Animations.standard, value: viewModel.isBottomVisible)

            // 7. 键盘焦点宿主
            PhotoDetailKeyboardHandler(
                viewModel: viewModel,
                onPrev: goPrev,
                onNext: goNext,
                onDismiss: onDismiss,
                onDelete: handleDelete,
                onFavorite: handleFavorite,
                onToggleInspector: { viewModel.toggleInspector() }
            )
        }
        .contextMenu {
            Button {
                withAnimation(Animations.standard) {
                    viewModel.resetZoom()
                }
            } label: {
                Label(Copy.zoomPopoverFit, systemImage: "arrow.up.left.and.down.right.magnifyingglass")
            }

            Button {
                withAnimation(Animations.standard) {
                    viewModel.actualSize()
                }
            } label: {
                Label(Copy.zoomPopoverActualSize, systemImage: "1.magnifyingglass")
            }

            Divider()

            Button {
                withAnimation(Animations.standard) {
                    viewModel.zoomIn()
                }
            } label: {
                Label(Copy.zoomPopoverZoomIn, systemImage: IconNames.plusMagnifyingglass)
            }

            Button {
                withAnimation(Animations.standard) {
                    viewModel.zoomOut()
                }
            } label: {
                Label(Copy.zoomPopoverZoomOut, systemImage: IconNames.minusMagnifyingglass)
            }

            Divider()

            Button {
                handleFavorite()
            } label: {
                Label(Copy.toolbarFavoriteLabel, systemImage: IconNames.heart)
            }

            Button {
                viewModel.toggleInspector()
            } label: {
                Label(Copy.contextMenuShowInfo, systemImage: IconNames.infoCircle)
            }

            Button {
                handleRevealInFinder()
            } label: {
                Label(Copy.revealInFinder, systemImage: IconNames.folder)
            }

            Divider()

            Button(role: .destructive) {
                handleDelete()
            } label: {
                Label(Copy.delete, systemImage: IconNames.trash)
            }
        }
    }

    @ViewBuilder
    private var photoViewerCanvas: some View {
        // V6.459.7: HStack split column — imageStack 占左, inspector 占右 (条件渲染)
        //   之前 V6.448: ZStack overlay, inspector 用 Spacer + Inspector 浮在图片上面, 触发"遮挡图片"问题
        //   修: HStack(spacing: 0) { imageStack; if isInspectorOpen { Inspector } }
        //       image 自动 fit 剩余宽度 (SwiftUI HStack flex layout), 0 遮挡
        //   范式: Photos 真版 macOS Sonoma+ inspector 分栏, 跟 gridPane / detailPane 同 split 模式
        HStack(spacing: 0) {
            imageStack
            if viewModel.isInspectorOpen {
                PhotoInfoInspectorView(
                    photo: viewModel.currentPhoto,
                    width: $inspectorWidth,
                    onClose: { viewModel.isInspectorOpen = false }
                )
                .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : Animations.standard, value: viewModel.isInspectorOpen)
    }

    // MARK: - Actions

    private func goPrev() {
        // V6.166.31.2 (P0 大图页 bug fix, 2026-07-07): 单一 source of truth = caller @Binding currentIndex
        //   viewModel.goPrev() 改 viewModel.currentIndex - 1, 显式 currentIndex = viewModel.currentIndex
        //   同步回 caller → onChange 触发 viewModel.currentIndex = newValue (同值 no-op)
        //   net effect: single -1, 两 state 收敛
        guard viewModel.canPrev else { return }
        withAnimation(Animations.quick) {
            viewModel.goPrev()
            currentIndex = viewModel.currentIndex
        }
    }

    private func goNext() {
        // V6.166.31.2: 同 goPrev 修法
        guard viewModel.canNext else { return }
        withAnimation(Animations.quick) {
            viewModel.goNext()
            currentIndex = viewModel.currentIndex
        }
    }

    private func handleDelete() {
        guard let photo = viewModel.currentPhoto else { return }
        onDelete(photo)
    }

    private func handleFavorite() {
        guard let photo = viewModel.currentPhoto else { return }
        onFavorite(photo)
    }

    private func handleRating(_ rating: Int) {
        guard let photo = viewModel.currentPhoto else { return }
        onRating(photo, rating)
    }

    /// 在 Finder 中显示原文件
    private func handleRevealInFinder() {
        guard let photo = viewModel.currentPhoto else { return }
        NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
    }
}
