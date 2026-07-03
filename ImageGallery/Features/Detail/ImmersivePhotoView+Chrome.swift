//
//  ImmersivePhotoView+Chrome.swift
//  ImageGallery
//
//  Immersive 浮层 (top + bottom chrome + 自动隐藏调度)
//  V6.96.37.1: 从 ImmersivePhotoView.swift 抽出 — 让主 file 收敛到 body 调度
//    - 11 行 scheduleChromeAutoHide (timer + cancel pattern)
//    - 85 行 topChrome (顶部文件名 + 关闭 + 信息按钮)
//    - 64 行 bottomChrome (底部翻页 + 缩放百分比 + reveal in finder)
//    - 共 160 行 (注释 1 + 9 函数 + 85 top + 64 bottom)
//  - 3 个 @State (isChromeVisible/isInspectorHidden/chromeHideTask) 留主 file 改 internal
//
//  V6.95.1 follow-up-5/6: chrome 自动隐藏 — 鼠标静止 0.5s 后淡出 (Photos 真版)
//    scheduleChromeAutoHide cancel 旧 task + 启动新 task, Task.sleep nanosecond
//  V6.95.1 follow-up-11: chevron 14pt + 28pt hover 背景, 索引 13pt rounded semibold
//  V6.95.1 follow-up-12: 大图左/右边缘 hover 状态 — QuickLook 风格大圆形翻页按钮
//  V6.95.34 (批 1 P0-1): .foregroundStyle(.white) + .background(.black.opacity(0.55)) — 浮岛视觉
//  V6.95.35 (批 2 P1-4): i 键 toggle 详情浮层 — computeOverlayWidth isInspectorHidden=true 返 nil
//  V6.95.40 (comprehensive audit C.2 风险 1): topChrome 720pt 居中宽 pill — 跟 Photos 真版 600-720pt 对齐
//  2026-06-29 P0-A1: bottomChrome 也加 .frame(maxWidth: 720) — 跟 topChrome 视觉对称
//
//  抽出后 — chrome 完全独立, 未来加右键菜单 / 快捷键提示时范式清楚
//

import SwiftUI

extension ImmersivePhotoView {
    // V6.95.1 follow-up-5/6: chrome 自动隐藏 timer — 0.5s 后淡出 (follow-up-6 加快)
    // V6.96.37.1: 改 internal — 跨 extension file
    func scheduleChromeAutoHide() {
        chromeHideTask?.cancel()
        // V6.213: 删 [weak self] + guard let self — SwiftUI View 是 struct, 不会 retain cycle
        //   V6.185.2 套用 actor-isolation 范式 (class actor 强 capture) 错用到 struct View 上
        // access-scan: ignore task_stored_without_weak_self SwiftUI View 是 struct, 不会 retain cycle
        // access-scan: ignore closure_self_capture SwiftUI View 是 struct, 不会 retain cycle
        // swift6-mode-scan: ignore task_sendable_self_capture SwiftUI View 是 value type, Sendable 默认
        chromeHideTask = Task { @MainActor in  // access-scan: ignore task_stored_without_weak_self SwiftUI View 是 struct, [weak self] 不适用
            try? await Task.sleep(nanoseconds: UInt64(WindowModeMetrics.chromeAutoHideDelay) * TimeConstants.nanosecondsPerSecond)
            guard !Task.isCancelled else { return }
            withAnimation(Animations.standard) { self.isChromeVisible = false }
        }
    }

    // V6.95.1: topChrome 顶部工具栏 — 文件名 + 关闭 + 信息按钮
    // V6.96.37.1: 改 internal — 跨 extension file
    var topChrome: some View {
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
                Image(systemName: isInspectorHidden ? IconNames.infoCircle : IconNames.infoCircleFill)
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
                Image(systemName: IconNames.xmark)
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

    // V6.96.37.1: 改 internal — 跨 extension file
    var bottomChrome: some View {
        // V6.95.1 follow-up-11: chevron 14pt + 28pt hover 背景, 索引 13pt (rounded semibold)
        HStack(spacing: Spacing.xxl) {
            // 上一张
            Button {
                goPrev()
            } label: {
                Image(systemName: IconNames.chevronLeft)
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
                Image(systemName: IconNames.chevronRight)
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
}
