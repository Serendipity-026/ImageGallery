//
//  Layout.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 集中管理 4 个尺寸 token:
//  - LayoutMetrics (视图局部尺寸字面量: 缩略图 corner / cell padding)
//  - SheetMetrics (sheet / window 尺寸: standard / compact / tall / sidebar preview)
//  - PopoverMetrics (popover 内部 padding/spacing)
//  - WindowModeMetrics (窗口模式: immersive / normal / viewer toolbar)
//
//  4 个 enum 互引用 (WindowModeMetrics 用 Spacing.lg/md 等), 集中维护。
//
//  V6.167 Layout 拆分史 (4 file, 业务 188 → 14, -93%):
//  1. Layout.swift (本 file, 16 行): 头 + import + Spacing 引用声明
//  2. +LayoutMetrics.swift (V6.167.1, 55 行): 视图局部尺寸 (icon / button / thumb / popover / toolbar 5 类 9 token)
//  3. +SheetAndPopoverMetrics.swift (V6.167.2, 66 行): UI 容器尺寸 (sheet 8 token + popover 2 token)
//  4. +WindowModeMetrics.swift (V6.167.3, 88 行): 窗口模式指标 (immersive chrome / overlay / chrome 自动隐藏 / retry 19 token)
//
//  业务 enum 全部抽到独立 file, 主 file 收口到 import 层
//

import SwiftUI
import AppKit

