//
//  PopoverStyleTokensTests.swift
//  ImageGalleryTests
//
//  V5.13：DesignTokens 静态 token 验证——间距/圆角/popover 视觉/工具栏/侧栏。
//  Token 是 V4.41-V4.79 视觉迭代沉淀，数字背后是 macOS Photos 紧凑感对齐决策，
//  测试锁住这些数字防意外改动。
//

import Testing
import SwiftUI
import AppKit
@testable import ImageGallery

struct PopoverStyleTokensTests {
    // MARK: - Spacing 间距系统

    @Test func spacingTokensAreFourMultiples() {
        #expect(Spacing.xs == 4)
        #expect(Spacing.sm == 8)
        #expect(Spacing.md == 12)
        #expect(Spacing.lg == 16)
        #expect(Spacing.xl == 20)
        #expect(Spacing.xxl == 24)
    }

    // MARK: - Radius 圆角系统

    @Test func radiusTokensAreCorrect() {
        #expect(Radius.sm == 6)
        #expect(Radius.md == 8)
        #expect(Radius.lg == 12)
        // V6.460+ (2026-07-08) 收口: V6.P1.1 (Phase 1 缩略图打磨, 2026-07-07) 把 Radius.thumb 4 → 6
        //   旧注释 V6.166.16 / V6.270 跟实际脱节 (旧 8 → 4, V6.P1.1 改 4 → 6 走 macOS Photos 真版 6pt 实测)
        //   测试锁住 token 防意外改动: 6 跟 macOS Photos 真版一致 (200pt cell 上 6pt = 3% 比例)
        #expect(Radius.thumb == 6)  // V6.P1.1: 4 → 6 (macOS Photos Sonoma+ Library cell 实测 6pt)
    }

    // MARK: - PopoverStyle 布局

    // V6.28 cleanup: popoverLayoutTokensMatchVersionedDecisions 删 (引用 V6.23 已删 dead tokens
    //   width/padding/columnGap — 0 caller, V6.23 dead code 清理时已删 token)
    //   sectionSpacing 仍 valid (10pt) — V4.64.0 紧凑感, 由其他 test 间接覆盖

    // MARK: - PopoverStyle item 高度/圆角/字号

    @Test func popoverItemTokensArePhotosCompact() {
        #expect(PopoverStyle.itemHeight == 24)         // V4.71.0
        #expect(PopoverStyle.itemCornerRadius == 4)    // V4.64.0
        #expect(PopoverStyle.itemFontSize == 12)       // V4.72.0
        #expect(PopoverStyle.iconFontSize == 15)       // V4.64.0
        #expect(PopoverStyle.sortItemFontSize == 13)   // V4.64.0
    }

    // MARK: - PopoverStyle 段头

    // V6.28 cleanup: popoverHeaderTokens 删 3 行 (headerFontSize/headerIconSize/headerIconSpacing)
    //   3 个 token V6.23 dead code 清理时已删 (注释自己说"未用")
    //   保留 headerUppercased + headerSeparatorHeight 验证
    @Test func popoverHeaderTokens() {
        #expect(PopoverStyle.headerUppercased == true)
        #expect(PopoverStyle.headerSeparatorHeight == 1)  // V4.53.0
    }

    // MARK: - PopoverStyle item padding + 段内间距

    @Test func popoverSegmentGapTokens() {
        #expect(PopoverStyle.segmentGap == 6)             // V4.42.0
        #expect(PopoverStyle.columnRowGap == 4)           // V4.42.0
        #expect(PopoverStyle.itemVerticalPadding == 6)    // V4.52.0
        #expect(PopoverStyle.itemHorizontalPadding == 8)  // V4.52.0
    }

    // MARK: - PopoverStyle 状态过渡 + host 圆角边框

    @Test func popoverHostAndTransitionTokens() {
        #expect(PopoverStyle.stateTransitionDuration == 0.15)  // V4.43.1
        // V6.166.16 (P0 fix): V6.x 调整 hostCornerRadius 12 → 10 (跟 Radius.appIcon 同值,
        //   借用 P5.2 token 沉淀, popover host 视觉跟 app icon 风格统一)
        #expect(PopoverStyle.hostCornerRadius == 10)
        #expect(PopoverStyle.hostBorderWidth == 0)             // V6.61: 0.5 → 0 (Photos 真版 popover 无 border)
    }

    // MARK: - PopoverStyle 4 类别行专用（V4.79.0 NEW）

    @Test func popoverCategoryRowTokens() {
        #expect(PopoverStyle.categoryRowHeight == 40)              // V5.63-3: 32 → 40
        #expect(PopoverStyle.categoryRowIconSize == 15)
        #expect(PopoverStyle.categoryRowChevronSize == 9)
        #expect(PopoverStyle.categoryRowCountBadgeSize == 10)      // V5.63-3: 11 → 10
        #expect(PopoverStyle.categoryRowCountBadgeHeight == 16)
        #expect(PopoverStyle.categoryRowCountBadgeOpacity == 0.10)  // V5.63-3: 0.12 → 0.10
    }

    // V6.95.51.1 (P4 fix, 2026-07-06): 删 toolbarStyleTokens test — ToolbarStyle dead code
    //   V6.95.51 (P3 清理) 删了主 target 的 enum ToolbarStyle (0 reader)
    //   但 PopoverStyleTokensTests 没跟着删 test — test 引用 dead type, 报 3 处编译错
    //   修法: 删整个 test func + MARK 注释
    //   行为 0 改 (test 测的 type 已删, test 本身也是 dead)

    // MARK: - SidebarStyle 行 + icon

    @Test func sidebarStyleRowTokens() {
        #expect(SidebarStyle.rowHeight == 28)
        #expect(SidebarStyle.rowHorizontalPadding == 8)
        #expect(SidebarStyle.rowBackgroundInset == 4)
        #expect(SidebarStyle.rowCornerRadius == Radius.sm)  // 与其他 UI 统一
        #expect(SidebarStyle.rowIconTextSpacing == 8)
        #expect(SidebarStyle.rowTextCountSpacing == 4)
    }

    @Test func sidebarStyleIconTokens() {
        #expect(SidebarStyle.iconSize == 13)
        #expect(SidebarStyle.iconFrameWidth == 18)
    }

    // V6.95.51.2 (P4 fix, 2026-07-06): 删 searchAndStatusBarMetrics test — 2 个 dead type
    //   V6.95.51 删了 enum SearchFieldMetrics + StatusBarMetrics (0 reader)
    //   修法: 删整个 test func + MARK 注释 (保留 windowChromeAndModeMetrics — WindowChrome/WindowModeMetrics 还存在)
    //   行为 0 改 (test 测的 type 已删)

    @Test func windowChromeAndModeMetrics() {
        #expect(WindowChrome.topInset == 0)
        #expect(WindowChrome.navButtonPadding == 12)
        #expect(WindowModeMetrics.viewerToolbarHeight == 32)
        #expect(WindowModeMetrics.viewerImagePadding == 40)
    }

    // MARK: - SidebarStyle 智能 folder 语义色

    @Test func sidebarStyleIconColorsAreFiveDistinctColors() {
        // 色板：HLS 60°+ 间隔（橙/蓝/紫/橙重复——4 类别中 trash 复用 orange）
        // V5.8 砍 iconColorFavorite 后剩 4 个色（duplicate/recent/large/trash）
        // 这里只验 duplicate ≠ recent ≠ large（避免重复用 orange）
        #expect(SidebarStyle.iconColorDuplicate != SidebarStyle.iconColorRecent)
        #expect(SidebarStyle.iconColorRecent != SidebarStyle.iconColorLarge)
        #expect(SidebarStyle.iconColorDuplicate != SidebarStyle.iconColorLarge)
    }
}
