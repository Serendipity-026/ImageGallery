//
//  Base+Spacing.swift
//  DesignTokens
//
//  V6.162.1: 抽 enum Spacing → 独立 file
//    - 4 的倍数间距系统: xxs(2) / xs(4) / xsPlus(6) / sm(8) / md(12) / lg(16) / xl(20) / xxl(24) / xxxl(32) / huge(48)
//    - 跟 V6.154 Visual 范式一致: 顶层 enum 整块抽到独立 file
//    - 主 file 243 → 221 (-22 行, -9%)
//    - 业务 0 改动, 引用方 Spacing.xs / Spacing.md / Spacing.lg 等不变
//

import SwiftUI

// MARK: - 间距系统（4 的倍数）

enum Spacing {
    static let xxs: CGFloat = 2     // V6.40: 极紧 — icon 描边 inset / checkmark 背景
    static let xs: CGFloat = 4      // 紧凑：chip 内边距
    static let sm: CGFloat = 8      // 小：元素间
    static let md: CGFloat = 12     // 中：组件内（默认）
    static let lg: CGFloat = 16     // 大：组件间
    static let xl: CGFloat = 20     // 特大：区域间
    static let xxl: CGFloat = 24    // 超大：主区域分隔

    // V6.40 (Polish): 行间距语义别名 — 已有 6 个数值 token, 但代码里用哪个
    //   取决于视觉意图. rowTight / rowNormal / rowLoose 让 "行间距" 语义清晰化:
    //   - rowTight (8pt)  = sidebar row / chip 内边距 / cell 内元素间距
    //   - rowNormal (16pt) = settings section 间 / detail panel section 间
    //   - rowLoose (24pt) = view mode 切换间 / 主区域分隔
    //   数值上跟 sm / lg / xxl 一一对应, 纯命名升级 — 后续 review 改起来方便
    // V6.95.3 (visual V-1.0): 6pt 半档 — 介于 xs (4) 和 sm (8) 之间
    //   Photos.app chip 间距 / FlowLayout item 间距 / Settings 短 label 间距都用 6pt
    //   之前 5 处用字面量 spacing: 6 (ActiveFiltersBar HStack / DetailView FlowLayout 等)
    static let xsPlus: CGFloat = 6
}
