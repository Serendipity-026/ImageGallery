//
//  Layout+LayoutMetrics.swift
//  DesignTokens
//
//  V6.167.1: 从 Layout.swift 抽 LayoutMetrics 整块 (L16-L58) 到独立 file.
//  业务边界: 视图局部尺寸字面量收口 — icon / button / 缩略图 / 视图列宽 / toolbar 5 类.
//  V6.95.4 (visual V-2.6) 引入, 跟 SheetMetrics / Spacing 一致设计原则.
//
//  跟 V6.164 Typography 范式 — 顶层 enum 整块抽, 跨 file extension 不能抽段.
//

import SwiftUI
// MARK: - V6.95.4 (visual V-2.6): LayoutMetrics — 视图局部尺寸字面量收口
//
// 用途: 收口 view 内部 .frame(width: N, height: N) 字面量
// 范围: 4 类 (icon 尺寸 / button 尺寸 / 缩略图拖拽预览尺寸 / 视图列宽)
//
// 设计原则 (跟 SheetMetrics / Spacing 一致):
//   - 高频字面量 (跨 3+ 文件) 才收 token, 单文件用 1 次保留字面量
//   - 跟 Photos.app 真版尺寸对齐 (16/20/24/28 + 28/32/36/44 button + 96 thumb drag)

enum LayoutMetrics {
    // MARK: - SF Symbol / Icon 尺寸 (4 档)
    /// 24pt — toolbar 主 icon / Settings row 标题 icon (大)
    static let iconMd: CGFloat = 24
    /// 28pt — immersive chrome button / 浮层大 icon (特大)
    static let iconLg: CGFloat = 28

    // MARK: - Button 尺寸 (3 档)
    /// 32pt — standard button (Photos 真版 button 默认)
    static let buttonMd: CGFloat = 32
    /// 44pt — 大 button (Photos 真版 toolbar slider track / immersive chrome 翻页按钮)
    static let buttonLg: CGFloat = 44

    // MARK: - 缩略图拖拽预览 (V3.7.2 起)
    /// 96pt — drag preview 缩略图尺寸 (PhotoThumbnailView dragPreview)
    static let thumbDrag: CGFloat = 96

    // MARK: - 视图列宽 (跟 SheetMetrics 互补)
    /// 200pt — sort popover 完整宽度
    static let popoverMedium: CGFloat = 200

    // MARK: - V6.95.6 (visual V-4 T3): Toolbar 专用尺寸
    /// 2026-06-29 P0 toolbar polish: 17pt → 15pt
    ///   Photos.app Sonoma+ 系统 toolbar 严格 15pt SF Symbol (NSToolbar standardSize)
    ///   17pt 偏大, 跟系统 NSToolbar 视觉不对齐
    ///   7 个 toolbar button 仍显式用 .font(.system(size: LayoutMetrics.toolbarIcon))
    static let toolbarIcon: CGFloat = 15
    /// 2026-06-29 P0 toolbar polish: 29pt → 28pt
    ///   macOS NSToolbar standardItemHeight 严格 28pt (Photos 真版)
    ///   15pt icon + (28-15)/2 = 6.5pt 上下 padding (SwiftUI 取整 ≈ 6pt)
    ///   固定 frame 让 hover bg 圆角矩形 视觉尺寸严格 28pt, 跟系统 toolbar 对齐
    ///   之前 29pt 偏大 1pt, 7 个 button 视觉"略胖"
    static let toolbarFrame: CGFloat = 28
}
