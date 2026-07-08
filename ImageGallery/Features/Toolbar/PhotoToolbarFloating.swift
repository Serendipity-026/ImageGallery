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
                // V6.P0.3 (Phase 0 工具栏打磨, 2026-07-07): material .thickMaterial → .regularMaterial + 删无效 .padding(.top, 12)
                //   之前 V6.150.3: .thickMaterial 偏灰 (light mode 下雾化明显, 跟 grid 内容背景差太大)
                //          + .padding(.top, 12) 在 toolbar 上无效 (SwiftUI .toolbar 不响应 padding, layout 由 NSToolbar 接管)
                //   Photos 真版 (macOS Sonoma+) 浮岛 toolbar: .regularMaterial (light mode 半透, dark mode 微暗)
                //   修: .thickMaterial → .regularMaterial + 删 .padding(.top, 12)
                //   0 业务代码改动, 视觉: 浮岛 toolbar 跟 grid 间 material 边界更 subtle
                .toolbarBackground(.regularMaterial, for: .windowToolbar)
                // 强制 visibility .visible (默认 macOS 是 .automatic, 浮动模式要 always visible)
                .toolbarBackgroundVisibility(.visible, for: .windowToolbar)
        } else {
            content
        }
    }


}
