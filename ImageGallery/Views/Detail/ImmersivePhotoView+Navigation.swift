//
//  ImmersivePhotoView+Navigation.swift
//  ImageGallery
//
//  Immersive 翻页逻辑 (键盘 + 边缘 QuickLook 风格按钮)
//  V6.96.37.2: 从 ImmersivePhotoView.swift 抽出 — 让主 file 收敛到 body 调度
//    - 66 行翻页段 (canPrev/canNext/goPrev/goNext/edgeChevronButton + MARK)
//  - 2 个 @State (isHoveringLeft/isHoveringRight) 留主 file 改 internal
//
//  V6.95.1 follow-up-12: 大图左/右边缘 hover 状态 — QuickLook 风格大圆形翻页按钮
//  V6.95.1 follow-up-12 P2-1: edgeChevronButton 56pt 圆形 transl material pill + 18pt chevron
//    位置: 大图水平居中, 距屏幕左/右 24pt (chrome 浮层风格)
//  V6.95.4 (visual V-2.3): 翻页按钮 shadow 改走 Elevation.dragging
//  V6.95.5 (visual V-3 P2-7): chrome 高光描边 → glassChromeHighlightCircle
//  V6.95.53 (V-7 P1 P0-2): 键盘翻图 chrome 重置 — scheduleChromeAutoHide (跟鼠标 hover 一致)
//    修前: 键盘翻页不动 chrome, 用户按了键翻图但看不到 "刚才我按了"
//  V6.125 (R-13 a11y P1): 翻页 button hint — 区分 prev/next (L178 prev / L180 next)
//  2026-06-29 fix (logic bug 3): disabled 态 opacity 0.3 → 0
//    修前: 边界 chevron disabled 时仍 hover 显示 (opacity 0.3 可见) — 误导用户
//    修后: 跟 Photos 真版一致, disabled 按钮 hover 不显示
//
//  抽出后 — 翻页逻辑完全独立, 未来加 ⌘[/⌘] 快捷键 / Touch Bar 翻页时范式清楚
//

import SwiftUI

extension ImmersivePhotoView {
    // MARK: - 翻页

    var canPrev: Bool { currentIndex > 0 }
    var canNext: Bool { currentIndex < photos.count - 1 }

    func goPrev() {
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

    func goNext() {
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
    func edgeChevronButton(systemName: String, isVisible: Bool, action: @escaping () -> Void, disabled: Bool) -> some View {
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
        .accessibilityHint(systemName == IconNames.chevronLeft ? Copy.a11yImmersivePrevHint : Copy.a11yImmersiveNextHint)
    }

}