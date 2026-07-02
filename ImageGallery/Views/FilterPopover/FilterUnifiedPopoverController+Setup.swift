//
//  FilterUnifiedPopoverController+Setup.swift
//  ImageGallery
//
//  V6.157.1: 抽 回调+数据+子视图+配置常量 段 → 独立 file
//    - 段 1 (回调): onStateChange (active, 外部 filterState 变化回调)
//    - 段 2 (数据): filterState (active, 内部状态)
//    - 段 3 (子视图引用): scrollView + expandedSection (categoryRows/checkButtons/shapeButtons/ratingRows/sectionContents/sectionSeparators V6.169.17 搬主 file)
//    - 段 4 (配置常量): preferredWidth / expandAnimationDuration 等 4 个 static let
//    - 跟 V6.156 PhotoStats 范式一致: 纯 class extension 段抽到独立 file
//    - 主 file 265 → 223 (-42 行, -16%)
//    - 业务 0 改动, 引用方 FilterUnifiedPopoverController.onStateChange / .filterState 不变
//
//  V6.169.17: 6 stored (categoryRows / checkButtons / shapeButtons / ratingRows / sectionContents / sectionSeparators) 从 +Setup 搬主 file (Swift 禁止 extension stored property, V6.157.1 漏修)
//    跟 V6.169.16 GridViewModel+Selection / +Sidebar 修法同范式
//

import AppKit

extension FilterUnifiedPopoverController {
    // MARK: - 回调

    var onStateChange: ((FilterState) -> Void)?

    // V6.169.17: 2 stored (filterState / expandedSection) 从 +Setup 搬主 file (Swift 禁止 extension stored property, V6.157.1 漏修)
    //   filterState 是 init 主入口, expandedSection 跟 V5.65 private(set) 一起搬
    // V5.63-2: 存 scrollView 引用——viewDidLayout 直接用, 替代脆弱的 view.subviews.first?.subviews.first 链
    //   weak var 在 extension 合法 (Swift 只禁 stored property, 不禁 weak 修饰), 保留在 +Setup
    private weak var scrollView: NSScrollView?

    // MARK: - 配置常量

    private static let preferredWidth: CGFloat = 280
    private static let maxHeight: CGFloat = 600
    private static let sectionContentPadding: CGFloat = 12  // V5.63-4: 8→12——与 CategoryRowView 12pt mainStack leading 对齐
    // V6.23 (token 清理): outerPadding 从 PopoverStyle.padding (已删) 改 hardcode 12pt
    //   跟 sectionContentPadding 同值, 之前 2 个 token 共享 12 是过度抽象
    private static let outerPadding: CGFloat = 12
    private static let sectionSpacing: CGFloat = 0
    // V5.63-2: scroller 宽度——contentInsets.right 用, 防止 chevron 被遮挡
    private static let scrollerInset: CGFloat = 15
    // V5.63-2: expand/collapse 动画时长——0.18s easeInOut
    // V6.95.22 (V-6 P1 T8): 0.18 → 0.20 — 对齐 SwiftUI Animations.popover (response 0.18 ≈ 200ms)
    //   之前 0.18s easeInOut 跟全局 SwiftUI 0.2s spring 节奏不齐, popover 动效错拍
    //   AppKit NSAnimationContext 不原生支持 spring, 沿用 easeInOut + 0.2s 数值对齐
    //   chevron fade-out 在 CategoryRowView.animateChevronRotation 同步 0.18→0.20
    private static let expandAnimationDuration: TimeInterval = 0.20
}
