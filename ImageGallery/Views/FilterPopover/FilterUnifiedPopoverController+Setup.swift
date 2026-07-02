//
//  FilterUnifiedPopoverController+Setup.swift
//  ImageGallery
//
//  V6.157.1: 抽 回调+数据+子视图+配置常量 段 → 独立 file
//    - 段 1 (回调): onStateChange (active, 外部 filterState 变化回调)
//    - 段 2 (数据): filterState (active, 内部状态 + 视图字典 checkButtons/shapeButtons/ratingRows)
//    - 段 3 (子视图引用): scrollView + 4 section header + 4 section content + 4 section separator
//    - 段 4 (配置常量): preferredWidth / expandAnimationDuration 等 4 个 static let
//    - 跟 V6.156 PhotoStats 范式一致: 纯 class extension 段抽到独立 file
//    - 主 file 265 → 223 (-42 行, -16%)
//    - 业务 0 改动, 引用方 FilterUnifiedPopoverController.onStateChange / .filterState 不变
//

import AppKit

extension FilterUnifiedPopoverController {
    // MARK: - 回调

    var onStateChange: ((FilterState) -> Void)?

    // MARK: - 数据

    private var filterState: FilterState

    // V5.63-1: 展开 section 状态——accordion 模式 (单 section 展开)
    private(set) var expandedSection: FilterCategory? = nil  // V5.65: 默认 .folder → nil——accordion 范式应全折叠, 用户主动开; private(set) 让测试可读

    // MARK: - 子视图引用

    private var categoryRows: [FilterCategory: CategoryRowView] = [:]
    // V5.62-2: button 引用——updateState 同步视觉
    private var checkButtons: [UUID: NSButton] = [:]   // folder + tag 共用
    private var shapeButtons: [PhotoShape: NSButton] = [:]
    private var ratingRows: [Int: RatingRowView] = [:]
    // V5.63-1: 4 个 section content 容器——visibility 通过折叠
    private var sectionContents: [FilterCategory: NSView] = [:]
    // V5.63-2: 存 scrollView 引用——viewDidLayout 直接用, 替代脆弱的 view.subviews.first?.subviews.first 链
    private weak var scrollView: NSScrollView?
    // V5.63-2: 存 4 个 section separator (1pt 分隔线)——之前 L127 创建但未加入视图 (dead code)
    private var sectionSeparators: [FilterCategory: NSBox] = [:]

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
    private static let expandAnimationDuration: TimeInterval = 0.20}
