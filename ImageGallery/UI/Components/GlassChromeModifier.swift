//
//  GlassChromeModifier.swift
//  ImageGallery
//
//  V6.95.5 (visual V-3 P2-7): 浮层 chrome 高光描边 modifier
//   抽 4 处 chrome 高光描边 (顶 0.10 / 底 0.02 LinearGradient, V6.95.35 降级) 共享 1 个 modifier
//   应用: ImmersivePhotoView right panel / topChrome / bottomChrome / 翻页 button
//   Photos 真版 chrome 风格: 半透明背景 + 顶部高光描边营造"玻璃感"
//
//   设计原则 (V4.18-V4.21 撤退教训):
//   - 不走 .glassEffect(.regular) — macOS 26 才支持, deployment 15.5 不可用
//   - 走保守版高光描边 (顶 0.18 / 底 0.04) — V6.95.1 part 6 follow-up-11 已加
//   - shape 跟被描边 view 一致 (RoundedRectangle / Capsule / Circle)
//   - lineWidth 0.5pt — Photos 真版 1pt 偏重
//

import SwiftUI

struct GlassChromeHighlight<S: InsettableShape>: ViewModifier {
    let shape: S
    let lineWidth: CGFloat

    init(shape: S, lineWidth: CGFloat = 0.5) {
        self.shape = shape
        self.lineWidth = lineWidth
    }

    func body(content: Content) -> some View {
        content.overlay(
            shape.strokeBorder(
                LinearGradient(
                    // V6.95.35 (批 2 P1-2): 高光降级 — 顶 0.10 / 底 0.02, Photos 真版更柔
                    colors: [Color.white.opacity(0.10), Color.white.opacity(0.02)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: lineWidth
            )
        )
    }
}

extension View {
    /// V6.95.5: chrome 浮层高光描边 — 顶部 0.18 / 底部 0.04 LinearGradient
    ///   跟 V6.95.1 part 6 follow-up-11 一致, 4 处 chrome 共享
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — generic (S: InsettableShape) + 3 个 convenience (cornerRadius: / capsule / circle), 不同 shape 类型 + lineWidth default
    func glassChromeHighlight<S: InsettableShape>(_ shape: S, lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: shape, lineWidth: lineWidth))
    }
}

// 便利重载 — Photos 真版 chrome 常用 3 shape
extension View {
    /// 圆角矩形高光描边 (right panel / popover 浮层)
    func glassChromeHighlight(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous, lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: RoundedRectangle(cornerRadius: cornerRadius, style: style), lineWidth: lineWidth))
    }
    /// Capsule 高光描边 (topChrome / bottomChrome 胶囊条)
    func glassChromeHighlightCapsule(lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: Capsule(), lineWidth: lineWidth))
    }
    /// Circle 高光描边 (翻页 button)
    func glassChromeHighlightCircle(lineWidth: CGFloat = 0.5) -> some View {
        modifier(GlassChromeHighlight(shape: Circle(), lineWidth: lineWidth))
    }
}
