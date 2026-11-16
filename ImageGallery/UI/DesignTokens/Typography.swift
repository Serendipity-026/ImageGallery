//
//  Typography.swift
//  DesignTokens
//
//  语义化字体层级: caption/body/title plus scene-specific display tokens.
//
//  设计原则：
//  - 正文与标题用系统 SF Pro，贴合 macOS 原生观感
//  - .rounded 只用于 viewer 浮层计数等有限的 chrome token（见 Typography+ChromeOverlay）
//  - 数字用 .monospacedDigit()，宽度稳定不抖
//  - 按"场景"扩展 token, 保证每个视觉场景都有专用 token
//

import SwiftUI

// MARK: - 字体
enum Typography {
    /// 二级标题（多选计数等，比 title 略大）— semantic font
    /// 支持 Dynamic Type.
    static let title2 = Font.title.weight(.medium)
    /// 面板标题（详情面板、设置面板）— semantic font
    /// Font.title2 默认 17pt semibold, 支持 Dynamic Type.
    static let title = Font.title2.weight(.semibold)
    /// 章节小标题 — semantic font
    /// Font.headline 默认 13pt semibold.
    static let headline = Font.headline
    /// 正文 — semantic font
    /// Font.body 默认 13pt.
    static let body = Font.body
    /// 辅助说明 — semantic font
    /// Font.caption 默认 11pt.
    static let caption = Font.caption
    /// 数字/计数（等宽）— semantic font + monospacedDigit
    static let captionMono = Font.caption.monospacedDigit()

    // 常用 semantic font token.
    /// macOS subheadline 默认 12pt regular — FilterPanelView / BatchRenameSheet 等用
    static let subheadline = Font.subheadline
    /// macOS callout 默认 12pt regular — SettingsView 描述 / ToastView 文本用
    static let callout = Font.callout
    /// macOS title3 默认 20pt regular — Settings 顶部 title 备用
    static let title3 = Font.title3
    /// macOS caption2 默认 11pt regular — 进度百分比 / 小 badge 用
    static let caption2 = Font.caption2
    /// macOS largeTitle 默认 26pt regular — 大标题备用
    static let largeTitle = Font.largeTitle
    /// 12pt 半档 — 介于 caption (11pt) 跟 body (13pt) 之间.
    /// 用于 toolbar 进度百分比 / 缩略图 hint / Settings row 描述.
    static let captionPlus = Font.system(size: 12)
    /// 空状态大图标（详情面板 Empty/MultiSelect 的大号 SF Symbol）
    ///   60pt 是装饰性 icon size, 不响应 Dynamic Type (图标不缩放)
    static let emptyStateIcon = Font.system(size: 60, weight: .light)

    // 场景化 display token.

    /// 整页空态 icon——比 emptyStateIcon 大 1.33x
    ///   - MainSplitView 整 sidebar 空 / ImmersivePhotoView 沉浸式空
    ///   - 区别于 emptyStateIcon (60pt) 卡片内空态——80pt 视觉上"整页都没东西"
    static let emptyStateIconLarge = Font.system(size: 80, weight: .light)

    /// 沉浸式大数字 (ImmersivePhotoView "1 / 5" 计数)
    ///   - 等宽数字——翻页时不抖

    /// 年份大标题 — semantic font
    ///   Photos.app "Years" 视图风格 — 年份是最大视觉锤
    ///   .largeTitle + bold + 等宽数字 (翻页时不抖), 自动响应 Dynamic Type
    static let yearTitle = Font.largeTitle.weight(.bold).monospacedDigit()

    /// 详情面板小标签 (DetailView "标签"/"删除" 等字段标题)
    static let detailLabel = Font.caption.weight(.bold)

    /// 日期 caption (cell 下方拍摄日期, masonry 模式)
    static let dateCaption = Font.body

    /// 详情面板计数 (DetailView "1 / 5" 切换计数)
    static let detailCount = Font.title2

    /// 沉浸式视图索引计数 (ImmersivePhotoView "1 / 5")
    ///   - 20pt (title3) + monospacedDigit()——翻页时数字宽度不抖
    ///   - 区别于 immersiveCount (44pt) 的"翻页箭头"图标——这里专用于小一号索引数字

    /// SettingsView 缩略图大小 slider 实时预览图标
    ///   - 100pt SF Symbol "photo" + scaleEffect 0.3..1.0 模拟缩略图大小

    // 装饰性 icon + form title.
    /// Onboarding 3-card 主图标 — 比 emptyStateIcon (60) 略大
    /// Section 顶部装饰 icon (MarqueeHintView / SmartFolderCreateSheet 等)
    ///   32pt 介于 icon (13-15) 和 hero (64) 之间, 视觉层级清晰
    static let sectionIcon = Font.system(size: 32, weight: .light)
    /// 侧边栏 section header (SidebarView "LIBRARY" / "SMART FOLDERS" 等分类标题)
    ///   - 11pt semibold + .textCase(.uppercase).tracking(0.8) 调用处加
    ///   - Photos 真版 sidebar section header 风格
    static let sidebarSectionHeader = Font.caption2.weight(.semibold)
    /// 沉浸式视图索引计数 (ImmersivePhotoView "1 / 5") 配套小号等宽数字
    ///   - 22pt (跟 detailCount 同号) + monospacedDigit()——翻页数字不抖
    ///   - 区别于 immersiveCount (44pt) 的"翻页箭头"图标
    static let immersiveIndexMono = Font.title2.monospacedDigit()
    /// 沉浸式视图"翻页箭头"图标 — 44pt
    ///   - 区别于 immersiveIndexMono (22pt) 数字
    static let immersiveCount = Font.system(size: 44, weight: .light)
    /// 整页 hero icon (SettingsView 缩略图 slider 实时预览) — 100pt
    ///   - 100pt SF Symbol "photo" + scaleEffect 0.3..1.0 模拟缩略图大小
    static let thumbnailPreview = Font.system(size: 100, weight: .light)
    /// 整页 hero icon (Onboarding 3-card 主图标) — 64pt
    ///   - 比 emptyStateIcon (60) 略大
    static let heroIcon = Font.system(size: 64, weight: .light)
    /// Form/sheet 标题 (SmartFolderCreateSheet "新建智能文件夹" 等)
    ///   用 .title2（22pt macOS 默认）替代写死的 20pt——响应 Dynamic Type
    static let formTitle = Font.title2
    /// Monospaced body — 文件名预览 (BatchRenameSheet) 等需要等宽的场景
    ///   跟 captionMono 区别: captionMono 是 11pt 等宽数字, bodyMono 是 13pt 等宽文字
    static let bodyMono = Font.system(.body, design: .monospaced)

    // MARK: - Settings form

    /// Native settings section heading: same optical size as a row label,
    /// semibold for grouping. macOS System Settings uses 13pt semibold here.
    static let settingsSectionTitle = Font.subheadline.weight(.semibold)
    /// Primary form label shared by settings rows and inspector fields.
    static let settingsRowTitle = Font.body
    /// Supporting explanation for a form row; kept one level below the label.
    static let settingsRowDescription = Font.caption

    /// EmptyStateView 圆形 backdrop 内 icon
    ///   48pt + light weight — 在 100pt 圆形内居中, Photos.app Sonoma+ 风格空状态视觉锤
    ///   跟 heroIcon (64) 同族但更紧凑 (跟圆形 backdrop 大小匹配)
    static let heroBackdropIcon = Font.system(size: 48, weight: .light)
    /// 段头折叠 chevron (12x12 折叠按钮)
    ///   9pt semibold — 段头最小视觉元素, 不抢 label/count 视觉权重
    ///   跟 section header 11pt semibold (sidebarSectionHeader) 形成 2pt 字号差, 视觉层级清晰
    static let sectionChevron = Font.system(size: 9, weight: .semibold)
}
