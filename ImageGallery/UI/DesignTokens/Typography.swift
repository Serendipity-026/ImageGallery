//
//  Typography.swift
//  DesignTokens
//
//  语义化字体层级: caption/body/title plus scene-specific display tokens.
//
//  默认字阶与用途见 docs/evidence/phase19/ds21/DS-02.1。
//  语义字体按当前环境解析。固定图标尺寸单独记录。

import SwiftUI

// MARK: - 字体
enum Typography {
    /// 文档加载失败和重复项预览的图标。
    static let largeTitle = Font.title.weight(.semibold)
    /// 弹窗、搜索和消息标题。详情与筛选使用 panelTitle。
    static let panelHeading = Font.title2.weight(.semibold)
    /// 强调标题。系统 headline 由环境解析字重。
    static let headline = Font.headline
    /// 通用正文及表单按钮使用 medium。
    static let body = Font.body.weight(.medium)
    /// 紧凑说明。面板辅助文字使用 panelSupporting。
    static let caption = Font.caption.weight(.medium)
    /// 数字/计数（等宽）— semantic font + monospacedDigit
    static let captionMono = Font.caption.weight(.medium).monospacedDigit()

    /// 列表中需要逐行比较的文件大小与日期。紧凑提示仍用 captionMono。
    static let tableMetadata = Font.subheadline.monospacedDigit()

    // 常用 semantic font token.
    /// 重命名模板标签及预览标题。
    static let subheadline = Font.subheadline.weight(.medium)
    /// 项目、标签和重复项分组。
    static let panelSectionTitle = Font.callout.weight(.semibold)
    /// 导航和消息正文。
    static let callout = Font.callout.weight(.medium)
    /// 设置说明与占位文案，使用 regular。
    static let supportingText = Font.callout
    /// 存储和播放错误图标。
    static let title3 = Font.title3.weight(.medium)
    /// 紧凑状态、进度与侧栏副标题。
    static let caption2 = Font.caption2.weight(.medium)
    /// Compact count for toolbar filters and unread messages.
    static let toolbarCountBadge = Font.caption2.weight(.semibold).monospacedDigit()

    // Shared by filter and information panels.
    static let panelTitle = Font.title3.weight(.semibold)
    static let panelGroupTitle = Font.subheadline.weight(.semibold)
    static let panelFieldLabel = Font.caption
    static let panelFieldValue = Font.callout
    static let panelReadout = panelFieldValue.monospacedDigit()
    static let panelSupporting = Font.caption
    static let panelAction = Font.callout.weight(.medium)

    // MARK: - 装饰性图标（不响应 Dynamic Type）

    static let playbackSkipIcon = Font.system(size: 19, weight: .medium)
    static let playbackVolumeIcon = Font.system(size: 16, weight: .medium)
    static let playbackClock = Font.title3.weight(.medium).monospacedDigit()
    static let playbackRate = Font.title3.weight(.semibold).monospacedDigit()
    static let playbackActionIcon = Font.system(size: 17, weight: .semibold)

    /// Section 顶部装饰 icon (MarqueeHintView / SmartFolderCreateSheet 等)
    ///   32pt 介于普通 icon (13-15) 和 hero (64) 之间, 视觉层级清晰
    static let sectionIcon = Font.system(size: 32, weight: .light)
    /// EmptyStateView 圆形 backdrop 内 icon
    ///   48pt + light weight — 在 100pt 圆形内居中, Photos.app Sonoma+ 风格空状态视觉锤
    static let heroBackdropIcon = Font.system(size: 48, weight: .light)

    // MARK: - 场景化排版

    /// 侧栏分组标签。
    static let sidebarSectionHeader = Font.caption.weight(.semibold)
    /// 智能项目图标选择器中的符号。
    static let formTitle = Font.title2
    /// 重命名预览等宽文字。captionMono 只对数字使用等宽。
    static let bodyMono = Font.system(.body, design: .monospaced).weight(.medium)
    // MARK: - Document paper (Markdown rendering)

    static let documentBody = Font.title3.weight(.regular)
    /// Document title inside the paper page (Markdown H1).
    static let documentTitle = Font.largeTitle.weight(.semibold)
    /// Document heading (Markdown H2).
    static let documentHeading = Font.title.weight(.semibold)
    /// Document subheading (Markdown H3).
    static let documentSubheading = Font.title2.weight(.semibold)
    /// Document minor heading (Markdown H4-H6).
    static let documentMinorHeading = Font.title3.weight(.semibold)
    static let documentTableHeader = Font.title3.weight(.medium)
    /// Document code block and inline code.
    static let documentCode = Font.system(.body, design: .monospaced)
    /// 段头折叠 chevron (12x12 折叠按钮)
    ///   9pt semibold — 段头最小视觉元素, 不抢 label/count 视觉权重
    static let sectionChevron = Font.system(size: 9, weight: .semibold)
    /// 表格评分列的星形字形（装饰性几何，不随 Dynamic Type）
    static let tableRatingFilledIcon = Font.system(size: 11)
    /// 表格评分列的未选圆点（装饰性几何，不随 Dynamic Type）。
    /// 7pt：4pt 的实心点在画布上只剩一个像素噪点，看不清也无法判读。
    static let tableRatingEmptyIcon = Font.system(size: 7)
    static let colorSwatchCheckmarkIcon = Font.system(size: 8, weight: .bold)

    // MARK: - Settings form

    /// 设置行标题。详情字段使用 panelFieldLabel 和 panelFieldValue。
    static let settingsRowTitle = Font.body.weight(.medium)
    /// 设置说明使用 regular，与行标题区分。
    static let settingsRowDescription = supportingText

    /// Settings controls supply an @ScaledMetric size so the intended compact
    /// baseline scales with the system's preferred text size.
    static func settingsSegment(size: CGFloat, selected: Bool) -> Font {
        Font.system(size: size, weight: selected ? .medium : .regular)
    }

    static func settingsSectionTitle(size: CGFloat) -> Font {
        Font.system(size: size, weight: .semibold)
    }
}
