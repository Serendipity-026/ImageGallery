//
//  Visual.swift
//  DesignTokens
//
//  DesignTokens 顶层 file (V6.154 拆 3 file, 主 file 收口, 26 行)
//    - Visual.swift (本 file, 26 行): 头 + import SwiftUI + import AppKit
//    - Visual+WindowChrome.swift (V6.154.1, 21 行): enum WindowChrome
//      - 窗口 chrome token: titlebar height / top inset / nav button padding
//    - Visual+SidebarStyle.swift (V6.154.2, 133 行): enum SidebarStyle
//      - 侧栏视觉 token: row / icon / label / 状态色 / icon color (5 色) / item / category row
//    - Visual+PopoverStyle.swift (V6.154.3, 151 行): enum PopoverStyle
//      - Popover 视觉 token: item / 状态色 (SwiftUI + AppKit 双实现) / 状态过渡 / host / category row
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 集中管理 3 个视觉 token:
//    WindowChrome / SidebarStyle / PopoverStyle — 互相 + 引用基础 (Surface/Radius/Spacing)
//
//  V6.154 拆 3 file (3 commit 拆法):
//    V6.154.1: 抽 enum WindowChrome → +WindowChrome.swift (主 file 282 → 274, -3%)
//    V6.154.2: 抽 enum SidebarStyle → +SidebarStyle.swift (主 file 274 → 153, -44%)
//    V6.154.3: 抽 enum PopoverStyle → +PopoverStyle.swift (主 file 153 → 14, -91%)
//
//  范式: 纯顶层 enum 整块抽到独立 file, 跟 V6.144 Copy 范式一致
//    0 业务逻辑改动, 0 调用方变化 (WindowChrome.topInset / SidebarStyle.rowHeight / PopoverStyle.segmentGap 直接访问不变)
//
import SwiftUI
import AppKit
