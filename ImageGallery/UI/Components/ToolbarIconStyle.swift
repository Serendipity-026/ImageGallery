//
//  ToolbarIconStyle.swift
//  ImageGallery
//
//  V6.96.34 (P0 toolbar style system): 统一 toolbar icon 视觉规范
//   解决 5 类不统一: 尺寸 / 字重 / 渲染模式 / 填充状态 / 点缀色
//   14 个 toolbar button + 1 zoom capsule button 全部走统一常量
//
//  跟 V6.95.4 (visual V-2.1) / V6.95.6 (V-4 T3) / V6.96.33 (hotfix #24) / V6.96.33.1 (#24.1) 范式对齐
//   复用 LayoutMetrics.toolbarIcon (15) + toolbarFrame (28), 不引入新尺寸
//   跟 Photos.app Sonoma+ / Finder / Mail 真版 NSToolbar 视觉对齐
//
//  阶段 1 计划:
//   - 1.1 (本 file): 新增统一常量 (尺寸 / 字重 / 渲染模式)
//   - 1.2: 14 个 toolbar button 引用 (5 file: Navigation / Selection / Layout / Filter / Import)
//   - 1.3: 状态色 3 档统一 (destructive .red / active accent tint / neutral default)
//   - 1.4: 填充状态 2 档 (toggleable fill / static outline)
//
//  阶段 2 计划:
//   - 2.1: 7 个 button .symbolEffect trigger 跟 .environment(\.toolbarToggled) 同步
//   - 2.2: 段视觉权重统一 (zoom 段 24 -> 28, 删 capsule 浮岛)
//
//  0 业务逻辑改动
//

import SwiftUI

/// V6.96.34: 统一 toolbar icon 视觉规范
///   14 个 toolbar button + 1 zoom capsule button 全部走这个 enum 的 static let
///   改 1 处全 toolbar 同步 — 未来加新 button 时 copy-paste 范式直接对齐
enum ToolbarIconStyle {
    /// Photos 真版 toolbar SF Symbol 尺寸 15pt (V6.95.6 V-4 T3 测量)
    ///   跟 LayoutMetrics.toolbarIcon 同值, 复用避免双常量
    static let size: CGFloat = LayoutMetrics.toolbarIcon

    /// Photos 真版 toolbar SF Symbol 字重 .regular
    ///   resting 态 .regular (默认), hover 态 .medium 走 ToolbarButtonStyle 内部 .fontWeight 切换
    ///   V6.95.4 (V-2.1) 范式: button 重启时 regular, hover 时 medium
    ///   V6.96.33.1 (hotfix #24.1) zoom 段硬编码 .regular 跟此范式一致
    static let weight: Font.Weight = .regular

    /// Photos 真版 NSToolbar standardItemHeight 28pt (V6.95.6 V-4 T3 测量)
    ///   15pt icon + (28-15)/2 = 6.5pt 上下 padding (SwiftUI 取整 ≈ 6pt)
    ///   跟 LayoutMetrics.toolbarFrame 同值, 复用避免双常量
    static let frame: CGFloat = LayoutMetrics.toolbarFrame

    /// Photos 真版 toolbar 渲染模式 .monochrome (跟 .hierarchical 二选一)
    ///   - .monochrome: tint 走 accent color, 视觉"实", Photos 真版 toolbar (Sonoma+) 全部走这
    ///   - .hierarchical: 分层 alpha, 视觉偏灰, native 感差 (V6.95.4 V-2.1 测量)
    ///   V6.95.4 注释: "Photos 真版用 monochrome (单色 + tint), 不用 hierarchical (分层 alpha)"
    ///   1 个例外: cancel import button 之前用 .hierarchical (V6.95.16.14), 阶段 1.3 删, 跟 14 个 button 对齐
    static let renderingMode: SymbolRenderingMode = .monochrome
}
