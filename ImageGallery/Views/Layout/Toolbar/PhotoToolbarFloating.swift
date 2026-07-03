//
//  PhotoToolbarFloating.swift
//  ImageGallery
//
//  V6.150.3: 抽 MainSplitToolbar FloatingToolbarModifier → MainSplitToolbar+Floating.swift + 主 file 收口
//    struct FloatingToolbarModifier: ViewModifier (L78-L98, 21 行)
//      - 玻璃材质 (.toolbarBackground(.thickMaterial, for: .windowToolbar))
//      - 强制 visibility .visible (.toolbarBackgroundVisibility(.visible, for: .windowToolbar))
//      - 顶部 padding 12pt (.padding(.top, 12))
//      - Photos.app 真版 macOS 浮动 toolbar 视觉一致
//    之前在 MainSplitToolbar.swift (主 file, V6.150.1 抽走 Style + V6.150.2 抽走 Actions 后剩 99 行, 含 FloatingToolbarModifier + 头; V6.271 主 file 删除, 头注释并入 PhotoToolbarView.swift)
//    抽出理由: FloatingToolbarModifier 21 行独立 — 跟 Style (V6.150.1) + Actions (V6.150.2) 主题归类
//    范式: struct 跨 file 抽 (跟 V6.150.1-2 范式一致)
//    0 业务改动, FloatingToolbarModifier 跨 file 可见
//
//  关联字段:
//    - MainSplitToolbar 主 file 收口到容器
//

import SwiftUI



struct FloatingToolbarModifier: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content
                // 玻璃材质 — 跟 macOS 真版浮动 toolbar 视觉一致
                .toolbarBackground(.thickMaterial, for: .windowToolbar)
                // 强制 visibility .visible (默认 macOS 是 .automatic, 浮动模式要 always visible)
                .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
                // 顶部 padding 留白 — 视觉上 toolbar 浮起, 跟窗口顶有间距
                //   12pt 是 Photos 真版浮动 toolbar 跟窗口顶的间距
                //   注: .safeAreaPadding 是 iOS-only API (跟 listSectionSpacing / EditMode 同源)
                //   改用 .padding(.top, 12) — macOS 等价
                .padding(.top, Spacing.md)
        } else {
            content
        }
    }


}
