//
//  MainSplitToolbar.swift
//  ImageGallery
//
//  MainSplitToolbar chrome 共享 — V6.150 拆 4 file (本 file 收口到容器)
//    V6.106 (R-2 方案 A) 起点: 从 MainSplitView.swift 抽 chrome 共享 — 4 type 1 file (251 行)
//    V6.150 拆 4 file (本 commit 收口):
//      - MainSplitToolbar.swift (本 file, ~30 行): 头 + 关联字段 + import
//      - MainSplitToolbar+Style.swift (V6.150.1, 147 行): EnvironmentValues ext + ToolbarButtonStyle + Button.toolbarSymbolButton ext
//      - MainSplitToolbar+Actions.swift (V6.150.2, 60 行): ToolbarActions (14 callback 集合)
//      - MainSplitToolbar+Floating.swift (V6.150.3, ~50 行): FloatingToolbarModifier (ViewModifier 玻璃浮动 toolbar)
//
//  4 type 主题归类:
//    - Style (V6.150.1): Button 视觉 (5 档优先级 disabled/toggled/pressed/hovered/resting, Photos 真版)
//    - Actions (V6.150.2): 14 callback 集合 (文件/视图/导航)
//    - Floating (V6.150.3): 浮动 toolbar ViewModifier (玻璃材质 + 12pt top padding)
//
//  范式: struct 跨 file 抽 (跟 V6.149 EmptyStateView 范式一致) — struct 抽出含整个 struct { ... } 块
//  0 业务逻辑改动, 4 type 全部 internal 跨 file 可见
//
//  关联字段:
//    - 3 个 +Xxx file 的 struct 全部 internal, 跨 file 直接访问 OK
//

import SwiftUI
