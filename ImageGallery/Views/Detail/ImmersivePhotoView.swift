//
//  ImmersivePhotoView.swift
//  ImageGallery
//
//  沉浸式全屏看图。
//  - 黑色背景，大图居中
//  - 翻页（左/右方向键、按钮）
//  - 顶部关闭按钮（Esc 退出）
//  - 缩放：双击放大（V2.6+）
//
//  V4.57.0: 顶/底 chrome 升级 transl material pill
//    之前：LinearGradient 黑色 60% → 透明 渐变带
//    现在：Capsule + VisualEffectMaterial(.popover)——macOS Photos 实际风格
//    仿 V4.45.0 + V4.47.0 popover transl material 范式
//    （material = .popover, state = .followsWindowActiveState, blendingMode = .withinWindow）
//
//  V6.95.1 part 6 follow-up-5: 窗口细节打磨 (polish)
//    - 顶部 chrome: 内容紧凑 (索引 + 文件名 + 关闭) + .help() tooltip + 居中最大宽度
//    - 底部 chrome: 进度条对比度提升 (浅灰 base + accent tint progress)
//    - 浮层 (overlay): 圆角 12pt + 阴影 16pt + 右边距 16pt + 响应式宽度
//    - 浮层响应式: 窗口 ≥1400 ideal 360pt, 1000~1400 compact 280pt, <1000 隐藏
//    - chrome 自动隐藏: 鼠标静止 0.5s 后 chrome 淡出, 移动后显示 (follow-up-6 加快)
//    - 加载失败: 显示 retry 按钮 + 文件名, 不再仅静态 fallback
//    - 进入动画: 大图 fade-in + 浮层 slide-in-from-trailing (1 次)
//    - chrome 跟浮层互不重叠: 浮层贴右, chrome 居中或底部独立, 不冲突
//
//  V6.95.1 part 6 follow-up-11: macOS 原生感 polish (P0 + P1)
//    P0: chrome 加 1pt 高光描边 (顶 0.18 / 底 0.04), 所有 button 加 hover 反馈
//    P0: 关闭按钮 22pt circle.fill → 12pt xmark + 24pt hover 背景
//    P0: chevron 44pt circle.fill → 14pt chevron + 28pt hover 背景
//    P0: 索引 22pt → 13pt (semibold rounded), 进度条宽度 120 → 100
//    P1: 浮层 background VisualEffectMaterial → .thinMaterial (更通透)
//    P1: 浮层圆角 14pt → 10pt (macOS Inspector 真版用 8~10pt)
//
//  V6.95.1 part 6 follow-up-12: macOS 原生感 polish (P2)
//    P2-1: 大图左/右边缘 hover 翻页按钮 (QuickLook 风格) — 屏幕左右各 1/4 区域 hover 触发大圆形翻页按钮
//    P2-3: Loading shimmer 改 Photos 风格 (centered spinner + 文件名, 替代当前全图 shimmer)
//    (P2-2 contextMenu 因 sandbox 限制撤销 — 后续用 SwiftUI 原生 .contextMenu + URL 工具重新做)
//

import SwiftUI

struct ImmersivePhotoView: View {
    let photos: [Photo]
    @Binding var currentIndex: Int
    let onDismiss: () -> Void
    // V6.95.1: 详情列回调 — 删除当前 photo / 错误信息
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    // V6.96.15 (P1-3): 收藏/评分 callback — Photos 真版快捷键 f/1-5/d
    //   onFavorite: toggle 当前 photo 收藏 (Photo.isFavoriteComputed: rating >= 5)
    //   onRating: 设置当前 photo 评分 (0-5, 0 = 清除)
    //   当前 photo 解析走 currentPhoto computed (跟 onDelete 同步)
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void

    // V6.95.53 (V-7 P3 a11y 4): Reduce Motion 降级 — 监听用户系统级 "减少动态效果"
    //   用户开 Reduce Motion (系统设置 → 辅助功能 → 显示器) → 不用 withAnimation, 直接赋值
    //   Photos 真版 (macOS Sonoma+) 行为: 减少动效下 chrome 切换无淡入淡出, 立即显隐
    //   之前 line 136 用 if reduceMotion 但缺 @Environment 注入, Xcode 16 编译报
    //     "Cannot find reduceMotion in scope" (ImmersivePhotoView.swift:136)
    //   修: 加 @Environment(\.accessibilityReduceMotion) private var reduceMotion: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion: Bool

    @State private var isChromeVisible = true
    // V6.95.35 (批 2 P1-4): i 键 toggle 详情浮层 — Photos 真版 inspector toggle 行为
    //   computeOverlayWidth 在 isInspectorHidden=true 时返回 nil, 浮层消失
    @State private var isInspectorHidden = false
    // V6.95.1 follow-up-5/6: chrome 自动隐藏定时器 — 鼠标静止 0.5s 后淡出 (follow-up-6 加快)
    @State private var chromeHideTask: Task<Void, Never>?
    // V6.95.1 follow-up-5: 首次进入动画 — initialAppear true 时大图透明, onAppear 触发淡入
    @State private var initialAppear = true
    // V6.95.1 follow-up-12: 大图左/右边缘 hover 状态 — 触发 QuickLook 风格大圆形翻页按钮
    @State private var isHoveringLeft = false
    @State private var isHoveringRight = false
    // V4.38.0: 异步大图加载——避免 4000px 大图在主线程解码卡 UI
    //   仿 PhotoGridView cell (V3.6.26) + DetailView bigImage (V4.9.5) 模式
    //   photo.id 变化时自动取消旧 task
    // V6.96.37: @State 改 internal — 跨 extension file (ImmersivePhotoView+ImageArea.swift)
    //   跟 V6.96.33.2 navTick 范式一致
    @State var loadedImage: NSImage?
    @State var loadFailed = false
    // V6.95.36 (批 3 P3-1): 加载进度 0-1 — 阶段式伪进度
    //   阶段标记: 0 启动 → 0.1 → 0.4 Data 读取完成 → 0.8 ImageIO 解码完成 → 1.0 set loadedImage
    //   不做真实字节级进度 (Data(contentsOf:options:progressHandler:) 在 async + URLSession 上下文有限制)
    //   Photos 真版: 阶段式 spinner → 缩略图 → 完整图, 不是字节级
    @State var loadProgress: Double = 0
    // 2026-06-29 fix (logic bug 1): retryNonce — retry 按钮触发 task 重跑
    //   之前: retry 只 set loadFailed=false, 但 .task(id: currentPhoto?.id) 的 id 没变
    //   SwiftUI 不会重跑 task → retry 按钮无效, 旧 loadFailed 状态被吞
    //   现在: retry 同时自增 retryNonce, .task(id: ...retryNonce) 监听, task 取消重跑
    @State var retryNonce: Int = 0
    // 2026-06-29 fix: LoadTaskKey — 包装 (UUID?, Int) 让 .task(id:) 满足 Equatable
    //   Swift 元组不自动 Equatable, 用 struct 显式实现
    // V6.96.37: 改 internal — 跨 extension file
    struct LoadTaskKey: Equatable {
        let photoID: UUID?
        let retryNonce: Int
    }
    // V6.95.11 (V-4 P2 T10): immersive 大图缩放/平移 — Photos.app 真版
    //   zoomScale: 1.0 = fit 适应窗口, > 1.0 = 实际像素放大 (最大 8x)
    //   panOffset: 缩放状态 pan 拖动偏移 (zoomScale = 1.0 时无意义)
    //   lastZoomScale: MagnificationGesture 的 start state (iOS 风格)
    //   双击切 fit ↔ 2x (Photos 真版行为), 捏合缩放, pan 拖动
    @State var zoomScale: CGFloat = 1.0
    @State var panOffset: CGSize = .zero
    @State var lastZoomScale: CGFloat = 1.0
    // V6.95.11: 缩放状态总开关 — true 时禁用 chrome 自动隐藏 + 翻页手势
    //   避免缩放时 chrome 突然消失 / 翻页导致用户操作被打断
    //   private var (非 @State) — computed property, 跟 zoomScale 同步, 不需要独立存储
    // V6.96.37: 改 internal — 跨 extension file
    var isZoomed: Bool { zoomScale > 1.01 }

    // V6.95.53 (V-7 P1 P1-1): zoom 百分比文字 — 智能 step
    //   round 整数 100/200/300/400 → 整数百分比
    //   1.0 → "Fit" (跟 Photos 真版行为一致)
    //   其他 (1.25 / 1.5 / 1.875 步长) → 普通百分比
    // V6.96.37: 改 internal — 跨 extension file
    var zoomPercentText: String {
        let percent = Int(zoomScale * 100)
        if percent == 100 { return "Fit" }
        if percent % 100 == 0 { return "\(percent)%" }
        return "\(percent)%"
    }

    /// 当前显示的图片
    private var currentPhoto: Photo? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex]
    }

    var body: some View {
        // V6.95.1 part 6 follow-up-5: GeometryReader 拿窗口尺寸 + 响应式浮层宽度
        //   GeometryReader 是浮层宽度响应的关键 — 窗口变窄时浮层收窄, < 1000 直接隐藏
        //   整个 immersive view 用 .preferredColorScheme(.dark) 强制暗色, 跟 Photos 沉浸式风格一致
        //   chrome 自动隐藏: mouseMoved 触发, Task 0.5s 后隐藏 (follow-up-6 加快)
        GeometryReader { proxy in
            let windowWidth = proxy.size.width
            let overlayWidth = computeOverlayWidth(windowWidth: windowWidth)

            ZStack(alignment: .trailing) {
                // 底层: 大图区 (单 panel 主区, 大图统一 padding 不被浮层挤压)
                imageArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        // V6.95.1 follow-up-5: 点击图片 → 切 chrome 显示状态 (而不是 toggle detail)
                        // V6.95.53 (V-7 P3 a11y 4): Reduce Motion 降级 — 不用 withAnimation, 直接赋值
                        if reduceMotion {
                            isChromeVisible.toggle()
                        } else {
                            withAnimation(Animations.quick) { isChromeVisible.toggle() }
                        }
                        scheduleChromeAutoHide()
                    }
                    // V6.95.35 (批 2 P1-1): 边缘 hover 按钮简化
                    //   之前 V6.95.1 follow-up-12 P2-1: 1/4 边缘分屏 + Color.clear hit testing
                    //   评审计指出: Photos Sonoma+ 真版是 "整图 hover 时透明 overlay + chevron"
                    //   而不是 1/4 边缘 hover 区 (那是 QuickLook 行为, 不是 Photos)
                    //   现在: 整图 hover 触发统一状态, < 800pt 直接不显示 (避免小窗口拥挤)
                    .overlay {
                        if windowWidth >= WindowModeMetrics.immersiveOverlayCompactBreakpoint {
                            // 整图透明 hover 区 (不是 1/4 边缘)
                            Color.clear
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(Rectangle())
                                .onContinuousHover { phase in
                                    switch phase {
                                    case .active:
                                        isHoveringLeft = true
                                        isHoveringRight = true
                                    case .ended:
                                        isHoveringLeft = false
                                        isHoveringRight = false
                                    }
                                }
                        }
                    }
                    .overlay {
                        // 大图左/右边缘 QuickLook 风格大圆形翻页按钮
                        //   hover 时 fade in, idle 时 fade out — Photos 真版行为
                        HStack {
                            edgeChevronButton(systemName: "chevron.left", isVisible: isHoveringLeft, action: goPrev, disabled: !canPrev)
                            Spacer()
                            edgeChevronButton(systemName: "chevron.right", isVisible: isHoveringRight, action: goNext, disabled: !canNext)
                        }
                        .padding(.horizontal, 24)
                        .opacity(isHoveringLeft || isHoveringRight ? 1 : 0)
                        .animation(Animations.standard, value: isHoveringLeft)
                        .animation(Animations.standard, value: isHoveringRight)
                    }


                // 浮层: DetailView (右对齐 overlay, 响应式宽度)
                //   hideBigImage=true: 大图已在底层, DetailView 内 bigImageCard 跳过
                //   浮层用 material 背景 + 圆角 + 阴影 区分于底层大图
                //   屏幕窄 (< 1000) 时直接不显示, 避免挤压大图到不可见
                if let photo = currentPhoto, let overlayW = overlayWidth {
                    DetailView(
                        photo: photo,
                        onDelete: { onDelete(photo) },
                        onPrev: goPrev,
                        onNext: goNext,
                        canPrev: canPrev,
                        canNext: canNext,
                        currentIndex: currentIndex + 1,
                        totalCount: photos.count,
                        onError: onError,
                        hideBigImage: true
                    )
                    .frame(width: overlayW)
                    // V6.95.1 follow-up-11: 浮层改用 .thinMaterial (macOS Inspector 真版) + 10pt 圆角 (原 12pt 过圆)
                    .background(.thinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous)
                            // V6.95.1 follow-up-11: LinearGradient 高光描边 (顶 0.18 / 底 0.04) — 跟 chrome 描边一致
                            .glassChromeHighlight(cornerRadius: Radius.sheet)
                    )
                    .shadow(
                        color: Elevation.floating.color,
                        radius: Elevation.floating.radius,
                        x: Elevation.floating.x,
                        y: Elevation.floating.y
                    )  // V6.95.35 (批 2 P1-2): 浮层阴影降级 → Elevation.floating (0.04/2/0)
                    //   评审计指出: Photos 真版浮层阴影 0.04/2/0, 极轻 ambient
                    //   之前 Elevation.subtle 0.08/2/1 偏强, 浮层像 "贴图" 浮在大图上
                    .padding(.trailing, WindowModeMetrics.immersiveOverlayEdgePadding)
                    .padding(.top, WindowModeMetrics.immersiveOverlayEdgePadding + WindowModeMetrics.immersiveTopOuterTop + 44)  // 顶部让出 chrome 高度
                    .padding(.bottom, WindowModeMetrics.immersiveOverlayEdgePadding + 80)  // 底部让出 bottom chrome 高度
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }

                // V6.95.1 part 6 follow-up-7: chrome 居中显示 — 屏幕垂直中央
                //   之前: topChrome 贴顶 + bottomChrome 贴底, 分散画面注意力
                //   现在: 两者都移到屏幕垂直中央 — topChrome 在中线上方 8pt, bottomChrome 在中线下方 8pt
                //   两者水平居中, 形成画面正中央一组 chrome 浮岛, 不贴边
                //   视觉: 大图占满主区, chrome 在画面正中, 像"画廊中央的说明牌"风格
                // V6.95.8 (V-5 T6): VStack spacing Spacing.lg (16pt) → Spacing.md (12pt)
                //   上下 chrome 浮岛间距收紧 — Photos 真版 immersive chrome 间距 12pt
                //   16pt 偏松, 两个 pill 之间留白过大
                // V6.95.34 (批 1 P0-3): chrome 顶贴 + 底贴布局
                //   之前 V6.95.1 改居中: topChrome/bottomChrome 移到屏幕垂直中央 — 评审计指出
                //   Photos Sonoma+ 真版 immersive chrome 是 "上贴 + 下贴" — 上 chrome 紧贴顶部
                //   安全区下沿 (距顶 ~32pt), 下 chrome 紧贴底部, 水平居中浮岛
                //   居中布局让 chrome "拦截" 大图视线, 大图被压扁
                //   改后: chrome 不再压画面, 大图占满主区
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    VStack(spacing: 0) {
                        topChrome
                            .opacity(isChromeVisible ? 1 : 0)
                            .animation(Animations.standard, value: isChromeVisible)
                        Spacer(minLength: 0)
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        if !photos.isEmpty {
                            bottomChrome
                                .opacity(isChromeVisible ? 1 : 0)
                                .animation(Animations.standard, value: isChromeVisible)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            // V6.95.1 follow-up-5: 鼠标移动触发 chrome 显示 + 重置自动隐藏 timer
            //   onContinuousHover: 鼠标进入/移动时持续触发, 离开时触发 isHovered = false
            //   GeometryReader 不能用 .onHover (无 hit testing), 用 background contentShape 接管
            .background(
                Color.clear
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active:
                            if !isChromeVisible {
                                withAnimation(Animations.quick) { isChromeVisible = true }
                            }
                            scheduleChromeAutoHide()
                        case .ended:
                            // 鼠标离开窗口时, 立即隐藏 chrome
                            chromeHideTask?.cancel()
                            withAnimation(Animations.standard) { isChromeVisible = false }
                        }
                    }
            )
            // V6.95.1 follow-up-5: 首次进入动画 — 大图 fade-in (modifier 加在外层 ZStack 上, 一次性)
            .opacity(initialAppear ? 0 : 1)
            .onAppear {
                withAnimation(Animations.standard) { initialAppear = false }
                scheduleChromeAutoHide()
            }
        }
        // 2026-06-29 fix: 加 .focusEffectDisabled(true) — 禁用系统 focus ring
        //   之前: .focusable() 单独用, 进入大图页时 macOS 自动画淡蓝色 NSColor.keyboardFocusIndicatorColor
        //   focus ring 围绕整个 immersive view 内容区, 破坏沉浸感
        //   用户反馈: '同时显示图片的窗口内容区会显示一圈淡蓝色边框'
        //   跟 PhotoThumbnailView V4.4.6 同样的修法 (focusable + focusEffectDisabled)
        //   immersive view 是全屏沉浸, focus ring 无视觉价值 (跟 Photos 真版一致)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { goPrev(); return .handled }
        .onKeyPress(.rightArrow) { goNext(); return .handled }
        .onKeyPress(.escape) { onDismiss(); return .handled }
        .onKeyPress(.space) { goNext(); return .handled }
        // V6.95.35 (批 2 P1-3): 缩放快捷键 — Photos 真版行为
        //   + / = → zoom in (1.25x step, 上限 8x);  -  → zoom out (0.8x step, 下限 1x)
        //   0       → reset (zoom = 1, pan = 0, lastZoom = 1) — Photos 真版 0 键 fit
        .onKeyPress("+") { zoomIn(); return .handled }
        .onKeyPress("=") { zoomIn(); return .handled }  // 美式键盘 =/+ 同键
        .onKeyPress("-") { zoomOut(); return .handled }
        // V6.95.35 的 0 键 resetZoom 移到下面 V6.96.16 统一处理 (跟清评分分流)
        // V6.95.35 (批 2 P1-4): i 键 toggle 详情浮层 — Photos 真版 inspector toggle
        //   之前: 浮层由 computeOverlayWidth 控制 (< 1000 隐藏), 用户无法主动 toggle
        //   现在: i 键 toggle isInspectorHidden — Photos 风格 "inspector 显示/隐藏"
        .onKeyPress("i") { isInspectorHidden.toggle(); return .handled }
        // V6.96.15 (P1-3 polish): 沉浸式快捷键 — Photos 真版范式
        //   f: toggle favorite (Photos 真版 f = favorite)
        //   1-5: set rating 1-5 (Photos 真版 数字键 = 评分)
        //   0: clear rating (Photos 真版 0 = no rating)
        //   d: delete current photo (Photos 真版 delete 键,SwiftUI KeyPress .delete 触发)
        //   行为: 直接调 onFavorite / onRating 闭包,ContentView 注入 model.grid.batchSetRating
        //   currentPhoto 是 computed 解析当前 photo, 跟 onDelete 共享
        .onKeyPress("f") {
            if let p = currentPhoto { onFavorite(p) }
            return .handled
        }
        .onKeyPress("d") {
            if let p = currentPhoto { onDelete(p) }
            return .handled
        }
        .onKeyPress("1") { if let p = currentPhoto { onRating(p, 1) }; return .handled }
        .onKeyPress("2") { if let p = currentPhoto { onRating(p, 2) }; return .handled }
        .onKeyPress("3") { if let p = currentPhoto { onRating(p, 3) }; return .handled }
        .onKeyPress("4") { if let p = currentPhoto { onRating(p, 4) }; return .handled }
        .onKeyPress("5") { if let p = currentPhoto { onRating(p, 5) }; return .handled }
        // V6.96.16 (fix 0 键双语义): 优先 reset zoom (zoom in state), 否则清评分
        //   V6.95.35: 0 键 = reset zoom
        //   V6.96.15: 0 键 = clear rating (新增)
        //   双 .onKeyPress('0') 后注册 fire 优先 — V6.96.15 清评分总跑, zoom reset 失效
        //   修: 合并 0 键 handler, 根据 isZoomed 分流
        //     - isZoomed = true: 0 键 reset zoom (Photos 真版 0 = fit, 用户主要场景)
        //     - isZoomed = false: 0 键清评分 (跟 1-5 数字键同源, 凑齐 0-5 评分语义)
        //   SwiftUI KeyPress handler 必须 return .handled — 两种 case 都 handled
        .onKeyPress("0") {
            if isZoomed {
                resetZoom()
            } else if let p = currentPhoto {
                onRating(p, 0)
            }
            return .handled
        }
        .preferredColorScheme(.dark)
        // V6.125 (R-13 a11y P1): 整体 a11y landmark
        //   .contain 保留子元素 focus, 跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c 同 pattern
        //   .isHeader — immersive view 视作独立内容区
        //   不加 Value — currentIndex 已经在 chrome 顶部朗读
        //   不用 .ignore — immersive 是全屏 overlay, 整体应该是 navigation landmark
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.a11yImmersiveLabel)
        .accessibilityAddTraits(.isHeader)
    }

    // V6.95.1 follow-up-5: 浮层宽度响应式计算 — 窗口 ≥1400 ideal 360pt, 1000~1400 compact 280pt, <1000 隐藏
    // V6.95.35 (批 2 P1-4): isInspectorHidden=true 时返回 nil (i 键 toggle 关闭)
    private func computeOverlayWidth(windowWidth: CGFloat) -> CGFloat? {
        if isInspectorHidden { return nil }
        if windowWidth < WindowModeMetrics.immersiveOverlayCompactBreakpoint { return nil }
        if windowWidth >= WindowModeMetrics.immersiveOverlayWideBreakpoint {
            return WindowModeMetrics.immersiveOverlayIdealWidth
        }
        return WindowModeMetrics.immersiveOverlayCompactWidth
    }

    // V6.95.1 follow-up-5/6: chrome 自动隐藏 timer — 0.5s 后淡出 (follow-up-6 加快)
    private func scheduleChromeAutoHide() {
        chromeHideTask?.cancel()
        chromeHideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(WindowModeMetrics.chromeAutoHideDelay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(Animations.standard) { isChromeVisible = false }
        }
    }


    // MARK: - Chrome

    private var topChrome: some View {
        HStack {
            // 文件名
            if let photo = currentPhoto {
                HStack(spacing: Spacing.sm) {
                    Text(photo.filename)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .font(Typography.body)
            }
            // V6.95.35 (批 2 P1-5): 缩放百分比浮岛 — Photos 真版显示 "100%" / "150%" / "200%"
            //   zoomScale = 1.0 时隐藏 (与 fit 状态视觉一致, 不喧宾夺主)
            //   zoomScale > 1.0 时显示百分比, 让用户知道当前缩放级别
            if isZoomed {
                // V6.95.53 (V-7 P1 P1-1): zoom 智能 step 文字
                //   zoomScale = 1.0 → "Fit" (适应窗口)
                //   zoomScale = 2.0/3.0/4.0 (round 整数) → 整数百分比 "200%" / "300%"
                //   其他 → Int(zoomScale * 100) (1.25x 步长下不圆整数)
                //   Photos 真版: 100% / 150% / 200% / 300% / 400% 是 round 整数; fit 状态显示 "Fit"
                Text(zoomPercentText)
                    .font(Typography.chromeIndex)
                    .foregroundStyle(.white.opacity(0.7))
                    .monospacedDigit()
                    .padding(.horizontal, Spacing.sm)
            }
            Spacer()
            // V6.96.15 (P1-4 polish): 顶部 chrome 加 ⓘ button — 跟 i 键 toggle inspector 联动
            //   Photos 真版: 沉浸式大图右上角有 ⓘ button,点 toggle inspector (详情列)
            //   之前: 只有 i 键 toggle,顶部 chrome 看不到 ⓘ — 用户发现性差
            //   修: 加 ⓘ button 直接 toggle isInspectorHidden (跟 i 键同源)
            //   icon: info.circle (Photos 真版),outline + .white 跟 chrome 整体风格一致
            //   位置: 关闭按钮 (X) 之前 — Photos 真版 ⓘ 在 X 左
            //   不绑 keyboardShortcut: 避免跟现有 .onKeyPress("i") 双触发
            //   behavior: 跟 i 键绑同一 isInspectorHidden — 用户点 button 或 i 都能 toggle
            Button {
                isInspectorHidden.toggle()
            } label: {
                // V6.95.53 (V-7 P1 P2-1): ⓘ button on/off 视觉 — 跟 i 键联动
                //   浮层开: info.circle.fill (实心) + 0.7 opacity (高亮)
                //   浮层关: info.circle (outline) + 0.5 opacity (淡化)
                //   Photos 真版: 浮层开按钮高亮表达 "on", 关按钮淡化
                Image(systemName: isInspectorHidden ? "info.circle" : "info.circle.fill")
                    .font(Typography.chromeCloseIcon)
                    .foregroundStyle(.white.opacity(isInspectorHidden ? 0.5 : 0.7))
                    .frame(width: LayoutMetrics.iconMd, height: LayoutMetrics.iconMd)
                    .contentShape(Circle())
            }
            .buttonStyle(ChromeIconButtonStyle())
            .help(isInspectorHidden ? "显示详情 (I)" : "隐藏详情 (I)")
            .accessibilityLabel(isInspectorHidden ? "显示详情" : "隐藏详情")
            // 关闭按钮 — V6.95.1 follow-up-11: 12pt xmark (无 circle.fill) + 24pt hover 背景
            // V6.95.53 (V-7 P1 P2-4): 加 ⌘W 快捷键
            //   之前: 只有 ⌘. (escape) 关, ⌘W (macOS 标准关窗快捷键) 没绑
            //   修: 加 ⌘W — 跟 macOS Photos / Preview 关窗行为一致
            //   风险 0: ⌘W 在 macOS 默认是关 window, 跟大图页 onDismiss 行为一致
            //   已绑 .escape 不冲突 — escape 优先级更高 (key event 先到)
            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(Typography.chromeCloseIcon)
                    .foregroundStyle(.white)
                    .frame(width: LayoutMetrics.iconMd, height: LayoutMetrics.iconMd)
                    .contentShape(Circle())
            }
            .buttonStyle(ChromeIconButtonStyle())
            .help("关闭 (⌘W)")
            .keyboardShortcut(.escape, modifiers: [])
            .keyboardShortcut("w", modifiers: .command)
        }
        .padding(.horizontal, WindowModeMetrics.immersiveTopHorizontalPadding)
        .padding(.vertical, WindowModeMetrics.immersiveTopVerticalPadding)
        .background(VisualEffectMaterial())
        .clipShape(Capsule())
        .glassChromeHighlightCapsule()
        .padding(.horizontal, WindowModeMetrics.immersiveTopOuterHorizontal)
        .padding(.top, WindowModeMetrics.immersiveTopOuterTop)
        // 2026-06-29 P0-A1: 加 .frame(maxWidth: 720) — chrome 变"居中宽 pill"
        //   之前: chrome 宽度 = 内容宽 (~280-400pt), 大窗口下 chrome 看起来"小"
        //   修后: 720pt 居中宽 pill, 1400pt 屏占 51%, 视觉"浮岛居中"
        //   Photos 真版 immersive chrome 严格 600-720pt 宽, 跟随窗口自适应
        .frame(maxWidth: 720)
    }

    private var bottomChrome: some View {
        // V6.95.1 follow-up-11: chevron 14pt + 28pt hover 背景, 索引 13pt (rounded semibold)
        HStack(spacing: Spacing.xxl) {
            // 上一张
            Button {
                goPrev()
            } label: {
                Image(systemName: "chevron.left")
                    .font(Typography.chromeChevron)
                    .foregroundStyle(.white)
                    .frame(width: LayoutMetrics.iconLg, height: LayoutMetrics.iconLg)
                    .contentShape(Circle())
            }
            .buttonStyle(ChromeIconButtonStyle())
            .disabled(!canPrev)

            Spacer()

            // V6.95.8 (V-5 T7): 索引 + 进度条 — 100 张限制删除
            //   之前: library > 100 时底部 chrome 无进度指示, 用户在大 library 翻图无位置反馈
            //   现在: 全部 library 显示 ProgressView 进度条, 宽度自适应 (80pt...140pt)
            //   - photos.count <= 50: 140pt 宽, 视觉充足
            //   - 50 < count <= 200: 100pt 宽, 默认
            //   - count > 200: 80pt 窄条, 不喧宾夺主
            //   实际 Photos 真版: progress bar 始终显示, 宽度跟 library 大小反比
            VStack(spacing: Spacing.xs) {
                Text(Copy.photoPosition1Indexed(current: currentIndex + 1, total: photos.count))
                    .font(Typography.chromeIndex)
                    .foregroundStyle(.white)
                if photos.count > 0 {
                    let progressWidth: CGFloat = photos.count <= 50 ? 140 : (photos.count <= 200 ? 100 : 80)
                    ProgressView(value: Double(currentIndex + 1), total: Double(photos.count))
                        .progressViewStyle(.linear)
                        .tint(.white)
                        .frame(width: progressWidth)
                }
            }

            Spacer()

            // 下一张
            Button {
                goNext()
            } label: {
                Image(systemName: "chevron.right")
                    .font(Typography.chromeChevron)
                    .foregroundStyle(.white)
                    .frame(width: LayoutMetrics.iconLg, height: LayoutMetrics.iconLg)
                    .contentShape(Circle())
            }
            .buttonStyle(ChromeIconButtonStyle())
            .disabled(!canNext)
        }
        .padding(.horizontal, WindowModeMetrics.immersiveBottomHorizontalPadding)
        .padding(.vertical, WindowModeMetrics.immersiveBottomVerticalPadding)
        .background(VisualEffectMaterial())
        .clipShape(Capsule())
        // V6.95.5 (visual V-3 P2-7): chrome 高光描边 → glassChromeHighlightCapsule
        .glassChromeHighlightCapsule()
        .padding(.horizontal, WindowModeMetrics.immersiveBottomOuterHorizontal)
        .padding(.bottom, WindowModeMetrics.immersiveBottomOuterBottom)
        // 2026-06-29 P0-A1: 加 .frame(maxWidth: 720) — 跟 topChrome 对称
        .frame(maxWidth: 720)
    }

    // MARK: - 翻页

    private var canPrev: Bool { currentIndex > 0 }
    private var canNext: Bool { currentIndex < photos.count - 1 }

    private func goPrev() {
        guard canPrev else { return }
        withAnimation(Animations.quick) {
            currentIndex -= 1
        }
        // V6.95.53 (V-7 P1 P0-2): 键盘翻图 chrome 重置
        //   Photos 真版: 键盘翻页时 chrome 重新淡入 0.5s (跟鼠标 hover 一致)
        //   之前: 键盘翻页不动 chrome, 用户按了键翻图但看不到 "刚才我按了"
        //   修: 调 scheduleChromeAutoHide() — chrome 立即显示, idle 0.5s 后淡出
        //   鼠标 hover (isHoveringLeft/Right) 仍走自己 scheduleChromeAutoHide
        scheduleChromeAutoHide()
    }

    private func goNext() {
        guard canNext else { return }
        withAnimation(Animations.quick) {
            currentIndex += 1
        }
        // V6.95.53 (V-7 P1 P0-2): 键盘翻图 chrome 重置 — 同 goPrev
        scheduleChromeAutoHide()
    }

    // V6.95.1 follow-up-12 P2-1: 大图左/右边缘 QuickLook 风格大圆形翻页按钮
    //   56pt 直径圆形 transl material pill + 18pt chevron + hover 高亮
    //   位置: 大图水平居中, 距屏幕左/右 24pt (chrome 浮层风格)
    //   视觉: QuickLook / Photos 真版风格 — 大图边缘 hover 时浮现
    @ViewBuilder
    private func edgeChevronButton(systemName: String, isVisible: Bool, action: @escaping () -> Void, disabled: Bool) -> some View {
        Button {
            action()
        } label: {
            Image(systemName: systemName)
                .font(Typography.chromeIslandIcon)
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(
                    Circle()
                        .fill(.thinMaterial)
                        .environment(\.colorScheme, .dark)  // 强制 dark material, 跟 immersive 暗色一致
                )
                .clipShape(Circle())
                // V6.95.5 (visual V-3 P2-7): chrome 高光描边 → glassChromeHighlightCircle
                .glassChromeHighlightCircle()
                // V6.95.4 (visual V-2.3): 翻页按钮 shadow 改走 Elevation.dragging
                //   0.30/8pt — 跟 Elevation.dragging 一致, 仅 y 差 1pt (2 vs 3) 是 chrome 紧密布局微调
                .shadow(color: Elevation.dragging.color, radius: Elevation.dragging.radius, x: 0, y: 2)
                // 2026-06-29 fix (logic bug 3): disabled 态 opacity 0.3 → 0
                //   之前: 边界 chevron disabled 时仍 hover 显示 (opacity 0.3 可见)
                //   视觉上像"可点"但 .disabled(true) 不响应 — 误导用户
                //   Photos 真版: disabled 按钮 hover 也不显示
                //   跟 V6.95.40.2 P2a/P2b (DetailView chevron 0.3 → 0.2) 同模式但更进一步
                .opacity(disabled ? 0 : (isVisible ? 1 : 0.8))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .scaleEffect(isVisible ? 1.0 : 0.8)
        // V6.125 (R-13 a11y P1): 翻页 button hint — 区分 prev / next
        //   edgeChevronButton 是 helper, 1 处改 2 处生效 (L178 prev / L180 next)
        //   hint 跟 V6.123 P0-b DetailView chevron 风格保持一致
        .accessibilityHint(systemName == "chevron.left" ? Copy.a11yImmersivePrevHint : Copy.a11yImmersiveNextHint)
    }
}

// V6.95.1 part 6 follow-up-11: chrome 按钮通用样式
//   macOS Photos 实际风格: idle 时无背景, hover 时半透明白圈出现 (0.12 opacity), 按下时 0.20 opacity
//   配合 button disabled 态自动透明 — 跟 systemButton 视觉一致
// V6.95.4 (visual V-2.4): immersive chrome button 升级 — 加 hover 反馈
//   之前 ChromeIconButtonStyle 只有 pressed (0.92 scale + 0.20 opacity) 反馈
//   缺 hover: 鼠标进入 chrome button 视觉无变化
//   Photos 真版行为: hover 时 background 0.12 → 0.16 (微亮), pressed 时 → 0.20
//   3 档: resting 0.12 / hover 0.16 / pressed 0.20
//   scale 跟 pressed 同步 (0.92) — hover 不缩, 保持 chrome 视觉稳定
struct ChromeIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let bgOpacity: Double = configuration.isPressed ? 0.20 : (isHovered ? 0.16 : 0.12)
        return configuration.label
            .background(
                Circle()
                    .fill(Color.white.opacity(bgOpacity))
                    .opacity(isEnabled ? 1 : 0.3)
                    .animation(Animations.quick, value: configuration.isPressed)
                    .animation(Animations.standard, value: isHovered)
            )
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(Animations.quick, value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}


// V6.95.11 (V-4 P2 T10): 双击大图 — fit ↔ 2x 切换, Photos 真版
//   fit (zoomScale<=1.01) 双击 → 放大到 2x, 居中, 清 pan
//   2x+ 双击 → 回到 fit, 清 pan
//   缩放动画用 Animations.standard 跟 toolbar 一致
extension ImmersivePhotoView {
    fileprivate func handleDoubleTap() {
        withAnimation(Animations.standard) {
            if isZoomed {
                zoomScale = 1.0
                panOffset = .zero
                lastZoomScale = 1.0
            } else {
                zoomScale = 2.0
                lastZoomScale = 2.0
            }
        }
        // 双击也触发 chrome 重置 (跟单击行为一致)
        scheduleChromeAutoHide()
    }

    // V6.95.35 (批 2 P1-3): 缩放快捷键辅助方法 — Photos 真版 +/=/-/0
    //   + / =  → 1.25x step 上限 8x;  -  → 0.8x step 下限 1x;  0  → reset
    private func zoomIn() {
        withAnimation(Animations.standard) {
            zoomScale = min(zoomScale * 1.25, 8.0)
            lastZoomScale = zoomScale
        }
    }
    private func zoomOut() {
        withAnimation(Animations.standard) {
            zoomScale = max(zoomScale * 0.8, 1.0)
            lastZoomScale = zoomScale
            if zoomScale <= 1.01 {
                panOffset = .zero
            }
        }
    }
    private func resetZoom() {
        withAnimation(Animations.standard) {
            zoomScale = 1.0
            panOffset = .zero
            lastZoomScale = 1.0
        }
    }

    // V6.95.36 (批 3 P3-1): 分阶段加载 + 进度回调
    //   不用真字节级进度 (Data(contentsOf:options:progressHandler:) 在 async 上下文不可靠,
    //   progressHandler 在非 URLSession 上下文可能不触发)
    //   阶段式伪进度: 0.4 Data 读取完成 → 0.8 ImageIO 解码完成 → 返回 1.0
    //   调用方 (imageArea .task) 用 onProgress 更新 loadProgress state
    //   返回 (NSImage?, Bool) — succeeded=false 时 img 为 nil
    private func loadImageWithProgress(
        at url: URL,
        maxPixelSize: CGFloat,
        onProgress: @MainActor @escaping (Double) -> Void
    ) async -> (NSImage?, Bool) {
        // V6.95.53 (V-7 P2 perf 1): 大图加载也走 ThumbnailCache
        //   之前: ImmersivePhotoView 大图用 loadImageWithProgress 私有版本, 完全绕过 ThumbnailCache
        //   后果: 用户翻图 → 翻回来 → 又重解码 (4000px 大图 1-2s)
        //   修: 开头查 ThumbnailCache (跟 ImageLoader.loadImageAsync 一致), 命中立即返回
        //   缓存命中时不更新 progress (避免 0.1 假进度)
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            return (cached, true)
        }
        // 阶段 1: Data 读取 (主线程外)
        // 2026-06-29 fix (logic bug 5): 内部 detached 加 checkCancellation — 父取消感知
        //   之前: detached 不关联父 .task, 父取消时子仍跑完 (CPU/IO 浪费)
        //   现在: try? Task.checkCancellation() — 父取消时立即抛 CancellationError 退出
        //   限制: Data(contentsOf:) 同步 IO 是原子操作, 可能 cancel 标志还没检查就已完成
        //   但 onProgress / onLoadedImage 都不会执行, 浪费大幅减少
        let data: Data? = await Task.detached(priority: .userInitiated) {
            try? Task.checkCancellation()
            return try? Data(contentsOf: url)
        }.value
        await onProgress(0.4)
        guard let data, !data.isEmpty else { return (nil, false) }

        // 阶段 2: ImageIO 解码 (主线程外) — 返回 (NSImage, cost) 用来存 ThumbnailCache
        let decoded: (image: NSImage, cost: Int)? = await Task.detached(priority: .userInitiated) {
            // 2026-06-29 fix (logic bug 5): 同样加 checkCancellation
            try? Task.checkCancellation()
            // 用 ImageIO 走 thumbnail 路径, 跟 ImageLoader.loadImageSync 一致
            guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
                return nil
            }
            let size = NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
            let image = NSImage(cgImage: cgImage, size: size)
            // V6.95.53 (V-7 P2 perf 1): 算 actual cost (跟 ImageLoader.loadImageSync L68 一致)
            //   cgImage.width × cgImage.height × 4 (RGBA 4 byte/pixel)
            let cost = cgImage.width * cgImage.height * 4
            return (image, cost)
        }.value
        await onProgress(0.8)
        guard let decoded else { return (nil, false) }
        // V6.95.53 (V-7 P2 perf 1): 大图加载完也存进 ThumbnailCache
        //   下次翻图 / 翻回来 → 立即命中, 免重解码 1-2s
        //   跟 ImageLoader.loadImageSync L69 一致 — caller 传 cost 实际 cgImage 尺寸
        //   注: 4000px 大图 ~64MB/张, 400MB 容量容纳 ~6 张 (够最近翻图), LRU 自动淘汰
        ThumbnailCache.shared.set(decoded.image, url: url, maxPixelSize: maxPixelSize, cost: decoded.cost)
        return (decoded.image, true)
    }
}
