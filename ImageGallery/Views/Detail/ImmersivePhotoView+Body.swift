//
//  ImmersivePhotoView+Body.swift
//  ImageGallery
//
//  V6.130.2: 抽 ImmersivePhotoView.bodyContent (var body) + computeOverlayWidth 到独立 file
//    跟 V6.119-129 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 / V6.126.3 / V6.127.3 / V6.128.3 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (协议 requirement)
//    跟 V6.127.3 范式: 把跟 body 紧接的辅助 (computeOverlayWidth) 一起抽走 — 保持 body 渲染上下文完整
//
//  关联字段:
//    - @State / @Binding / @AppStorage 全部在主 file (property wrapper 不可 extension 内 declare)
//    - currentPhoto / isZoomed / zoomPercentText computed var 都在主 file (跟 @State 紧接, 范式)
//    - +Chrome.swift (V6.96.37.1) / +ChromeStyle.swift / +ImageArea.swift / +Navigation.swift 4 个既有 extension
//      + +ZoomAndLoad.swift (V6.130.1) — 5 个 extension file 都被 bodyContent 调
//    - WindowModeMetrics (Models/UI/WindowModeMetrics.swift) — computeOverlayWidth 读
//

import Foundation
import SwiftUI

extension ImmersivePhotoView {
    var bodyContent: some View {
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

}
