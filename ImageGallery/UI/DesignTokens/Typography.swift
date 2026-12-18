//
//  Typography.swift
//  DesignTokens
//
//  语义化字体层级: caption/body/title plus scene-specific display tokens.
//
//  设计原则：
//  - 正文与标题用系统 SF Pro，贴合 macOS 原生观感
//  - 所有文字 token 使用系统 SF Pro 语义字体；不用 .rounded
//  - 数字用 .monospacedDigit()，宽度稳定不抖
//  - 只为有真实调用点的场景保留 token；装饰性大图标是唯一允许硬编码尺寸处
//

import SwiftUI

// MARK: - 字体
enum Typography {
    /// 大标题（快捷键表、重复项等）— semantic font
    /// 支持 Dynamic Type.
    static let largeTitle = Font.title.weight(.semibold)
    /// 面板标题（详情面板、设置面板）— semantic font
    /// Font.title2 默认 17pt semibold, 支持 Dynamic Type.
    static let panelHeading = Font.title2.weight(.semibold)
    /// 章节小标题 — semantic font
    /// Font.headline 默认 13pt semibold.
    static let headline = Font.headline
    /// 正文 — semantic font
    /// Font.body 默认 13pt.
    static let body = Font.body.weight(.medium)
    /// 辅助说明 — semantic font
    /// Font.caption 默认 11pt.
    static let caption = Font.caption.weight(.medium)
    /// 数字/计数（等宽）— semantic font + monospacedDigit
    static let captionMono = Font.caption.weight(.medium).monospacedDigit()

    // 常用 semantic font token.
    /// macOS subheadline 默认 11pt — FilterPanelView / BatchRenameSheet 等用
    static let subheadline = Font.subheadline.weight(.medium)
    /// 面板内分组标题 — 12pt semibold。比侧栏 10pt 分组标签高一级，
    /// 让筛选/详情面板的「标签 / 形状 / 最低评分」成为可扫描的分组，而不是正文。
    static let panelSectionTitle = Font.callout.weight(.semibold)
    /// macOS callout 默认 12pt regular — SettingsView 描述 / ToastView 文本用
    static let callout = Font.callout.weight(.medium)
    /// 说明文字 — 12pt regular。用于设置项、安装页等「解释一句」的位置；
    /// 与 10pt 等宽元数据（大小/日期）和 13pt 行标题拉开层级。
    static let supportingText = Font.callout
    /// macOS title3 默认 20pt regular — Settings 顶部 title 备用
    static let title3 = Font.title3.weight(.medium)
    /// macOS caption2 默认 10pt regular — 进度百分比 / 小 badge 用
    static let caption2 = Font.caption2.weight(.medium)
    /// Compact count for toolbar filters and unread messages.
    static let toolbarCountBadge = Font.caption2.weight(.semibold).monospacedDigit()

    // Shared by filter and information panels.
    static let panelTitle = Font.title3.weight(.semibold)
    static let panelGroupTitle = Font.subheadline.weight(.semibold)
    static let panelFieldLabel = Font.caption
    static let panelFieldValue = Font.callout
    static let panelSupporting = Font.caption
    static let panelAction = Font.callout.weight(.medium)

    // MARK: - 装饰性图标（不响应 Dynamic Type）

    static let audioWaveformIcon = Font.system(size: 42)
    static let playbackActionIcon = Font.system(size: 17, weight: .semibold)

    /// Section 顶部装饰 icon (MarqueeHintView / SmartFolderCreateSheet 等)
    ///   32pt 介于普通 icon (13-15) 和 hero (64) 之间, 视觉层级清晰
    static let sectionIcon = Font.system(size: 32, weight: .light)
    /// EmptyStateView 圆形 backdrop 内 icon
    ///   48pt + light weight — 在 100pt 圆形内居中, Photos.app Sonoma+ 风格空状态视觉锤
    static let heroBackdropIcon = Font.system(size: 48, weight: .light)

    // MARK: - 场景化排版

    /// 侧边栏 section header (SidebarView "LIBRARY" / "SMART FOLDERS" 等分类标题)
    ///   - 11pt semibold + .textCase(.uppercase).tracking(0.8) 调用处加
    ///   - Photos 真版 sidebar section header 风格
    static let sidebarSectionHeader = Font.caption.weight(.semibold)
    /// Form/sheet 标题 (SmartFolderCreateSheet "新建智能文件夹" 等)
    ///   用 .title2（22pt macOS 默认）替代写死的 20pt——响应 Dynamic Type
    static let formTitle = Font.title2
    /// Monospaced body — 文件名预览 (BatchRenameSheet) 等需要等宽的场景
    ///   跟 captionMono 区别: captionMono 是 11pt 等宽数字, bodyMono 是 13pt 等宽文字
    static let bodyMono = Font.system(.body, design: .monospaced).weight(.medium)
    // MARK: - Document paper (Markdown rendering)

    /// Document title inside the paper page (Markdown H1).
    static let documentTitle = Font.largeTitle.weight(.semibold)
    /// Document heading (Markdown H2).
    static let documentHeading = Font.title2.weight(.semibold)
    /// Document subheading (Markdown H3).
    static let documentSubheading = Font.title3.weight(.semibold)
    /// Document minor heading (Markdown H4-H6).
    static let documentMinorHeading = Font.headline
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

    // MARK: - Settings form

    /// Primary form label shared by settings rows and inspector fields.
    static let settingsRowTitle = Font.body.weight(.medium)
    /// Supporting explanation for a form row; kept one level below the label.
    /// 12pt regular：旧的 10pt 会和列表元数据混成同一层，13pt 又会和标题打架。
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
