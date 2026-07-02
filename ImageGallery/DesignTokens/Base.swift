//
//  Base.swift
//  DesignTokens
//
//  V6.162 拆 4 file (主 file 收口, 39 行):
//    - Base.swift (本 file, 39 行): 头 + import SwiftUI + import AppKit
//      (历史: V6.101.0 拆出, 集中管理 5 个基础 token: Spacing/Radius/Surface/Elevation/Material)
//    - Base+Spacing.swift (V6.162.1, 35 行): enum Spacing
//      - 4 的倍数间距系统: xxs(2)/xs(4)/xsPlus(6)/sm(8)/md(12)/lg(16)/xl(20)/xxl(24)/xxxl(32)/huge(48)
//    - Base+Radius.swift (V6.162.2, 58 行): enum Radius
//      - 圆角系统: sm(6)/md(8)/lg(10)/xl(12) + popover(8)/sheet(10)/floating(12)
//    - Base+Surface.swift (V6.162.3, 112 行): enum Surface
//      - V3.1 NEW Photos.app 风格语义化表面色 (99 行 V6.162 最大段)
//      - 画布/文字/背景/边框/卡片/工具栏/colorScheme-aware rating/toast
//    - Base+Effects.swift (V6.162.4, 80 行): struct ElevationStyle + enum Elevation + enum Material
//      - 阴影系统 (V3.1 NEW): 4 个标准层级 (none/subtle/card/floating/toast)
//      - 材质 token (V4.0.0 NEW): dropOverlay .regularMaterial
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 集中管理 5 个基础 token:
//  - Spacing (4pt 倍数间距系统)
//  - Radius (圆角系统)
//  - Surface (语义化表面色, 自适应暗色)
//  - Elevation (微妙阴影系统, 含 ElevationStyle struct)
//  - Material (材质 token: .regularMaterial / .quaternary 等)
//
//  跨 enum 引用最密的一类 (Surface 被引用 8+ 次, Spacing 8+ 次), 集中维护
//  避免 caller 重复 import 多个文件。
//
//  V6.162 拆 4 file (4 commit 拆法):
//    V6.162.1: 抽 enum Spacing → +Spacing.swift (主 file 243 → 221, -9%)
//    V6.162.2: 抽 enum Radius → +Radius.swift (主 file 221 → 176, -20%)
//    V6.162.3: 抽 enum Surface → +Surface.swift (主 file 176 → 83, -53%)
//    V6.162.4: 抽 ElevationStyle + Elevation + Material → +Effects.swift (主 file 83 → 39, -53%)
//
//  范式: 顶层 enum/struct 整块抽到独立 file, 跟 V6.154 Visual 范式一致
//    0 业务逻辑改动, 0 调用方变化 (Spacing.xs / Radius.sm / Surface.canvas / Elevation.card / Material.dropOverlay 直接访问不变)
//
import SwiftUI
import AppKit
