//
//  Typography.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出。
//  语义化字体层级 (V3.1 NEW): caption/body/title/... 全 app 统一引用。
//

import SwiftUI
// MARK: - 字体（V3.1 NEW：语义化字体层级）
//
// 设计原则：
// - 标题用 .rounded（SF Pro Rounded），更友好亲切
// - 数字用 .monospacedDigit()，宽度稳定不抖
// - V5.45: 按"场景"扩展 token（不按"权重"）——保证每个视觉场景都有专用 token
//   之前 7 个 token 太通用, 实际场景里 11+ 处写死 .system(size: ...) 散落
//   增 6 个场景化 token 后, 13 个 token 全覆盖 codebase 所有字号

enum Typography {
    /// V6.33.2: 二级标题（多选计数等，比 title 略大）— semantic font
    ///   Font.title macOS 14+ 默认 22pt medium, 跟 V6.33.1 之前 22pt medium 一致
    ///   支持 .dynamicTypeSize (V6.33.1 FontScale 注入) — 选 舒适/超大 时自动放大
    static let title2 = Font.title.weight(.medium)
    /// 面板标题（详情面板、设置面板）— semantic font
    ///   Font.title2 默认 17pt semibold — 之前 20pt, 略小但支持 Dynamic Type
    ///   .rounded design 通过 .design(.rounded) 保持 (如果 SwiftUI 提供)
    static let title = Font.title2.weight(.semibold)
    /// 章节小标题 — semantic font
    ///   Font.headline 默认 13pt semibold — 之前 15pt, 略小
    static let headline = Font.headline
    /// 正文 — semantic font
    ///   Font.body 默认 13pt — 跟 V6.33.1 之前 13pt 一致
    static let body = Font.body
    /// 辅助说明 — semantic font
    ///   Font.caption 默认 11pt — 跟 V6.33.1 之前 11pt 一致
    static let caption = Font.caption
    /// 数字/计数（等宽）— semantic font + monospacedDigit
    static let captionMono = Font.caption.monospacedDigit()

    // V6.95.3 (visual V-1.0): 补 5 个 semantic font token — 收口 51 处字面量
    //   之前 .font(.subheadline) / .callout / .title3 / .caption2 / .largeTitle 全走字面量
    //   现在统一到 Typography.* 收口, 改一处全 app 同步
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
    /// V6.95.4 (visual V-2.5): 12pt 半档 — 介于 caption (11pt) 跟 body (13pt) 之间
    ///   toolbar 进度百分比 / 缩略图 hint / Settings row 描述
    ///   11pt 在 toolbar 偏小, 13pt 偏大, 12pt 是 macOS 真版 Photos 进度文字尺寸
    static let captionPlus = Font.system(size: 12)
    /// 空状态大图标（详情面板 Empty/MultiSelect 的大号 SF Symbol）
    ///   60pt 是装饰性 icon size, 不响应 Dynamic Type (图标不缩放)
    static let emptyStateIcon = Font.system(size: 60, weight: .light)

    // V5.45: 按场景扩展 6 个新 token——之前散落写死 11 处 .system(size: ...) 统一收纳

    /// V5.45 NEW: 整页空态 icon——比 emptyStateIcon 大 1.33x
    ///   - MainSplitView 整 sidebar 空 / ImmersivePhotoView 沉浸式空
    ///   - 区别于 emptyStateIcon (60pt) 卡片内空态——80pt 视觉上"整页都没东西"
    static let emptyStateIconLarge = Font.system(size: 80, weight: .light)

    /// V5.45 NEW: 沉浸式大数字 (ImmersivePhotoView "1 / 5" 计数)
    ///   - 等宽数字——翻页时不抖

    /// V6.78: 年份大标题 — semantic font
    ///   Photos.app "Years" 视图风格 — 年份是最大视觉锤
    ///   V6.45 之前 .system(size: 34) 硬编码不响应 Dynamic Type
    ///   改 .largeTitle.weight(.bold).monospacedDigit() — .largeTitle 是 macOS 大标题 (28pt)
    ///   + bold + 等宽数字 (翻页时不抖), 自动响应 Dynamic Type
    static let yearTitle = Font.largeTitle.weight(.bold).monospacedDigit()

    /// V5.45 NEW: 详情面板小标签 (DetailView "标签"/"删除" 等字段标题)
    ///   - 比 caption (11pt) 大 1pt + bold——视觉层级清晰
    /// V6.33.3: semantic font — .caption.weight(.bold) (11pt bold 替代 12pt bold)
    static let detailLabel = Font.caption.weight(.bold)

    /// V5.45 NEW: 日期 caption (cell 下方拍摄日期, masonry 模式)
    ///   - 同 body 13pt 但 weight: regular——cell 内信息"次要"层级
    /// V6.33.3: semantic font — .body (跟 body 同 size, 自动响应 Dynamic Type)
    static let dateCaption = Font.body

    /// V5.45 NEW: 详情面板计数 (DetailView "1 / 5" 切换计数)
    ///   - 同 title2 (22pt) 但 weight: medium——大但比 title 略轻
    /// V6.33.3: semantic font — .title2 (22pt macOS 默认), 跟 Typography.title2 一致
    static let detailCount = Font.title2

    /// V6.12: 沉浸式视图索引计数 (ImmersivePhotoView "1 / 5") (Q11)
    ///   - 20pt (title3) + monospacedDigit()——翻页时数字宽度不抖
    ///   - 区别于 immersiveCount (44pt) 的"翻页箭头"图标——这里专用于小一号索引数字

    /// V6.12: SettingsView 缩略图大小 slider 实时预览图标 (Q13)
    ///   - 100pt SF Symbol "photo" + scaleEffect 0.3..1.0 模拟缩略图大小

    // V6.40 (Polish): 装饰性 icon + form title — 之前 4 处 .system(size: ...) 字面量
    /// Onboarding 3-card 主图标 — 比 emptyStateIcon (60) 略大
    /// Section 顶部装饰 icon (MarqueeHintView / SmartFolderCreateSheet 等)
    ///   32pt 介于 icon (13-15) 和 hero (64) 之间, 视觉层级清晰
    static let sectionIcon = Font.system(size: 32, weight: .light)
    /// V6.78 NEW: 侧边栏 section header (SidebarView "LIBRARY" / "SMART FOLDERS" 等分类标题)
    ///   - 11pt semibold + .textCase(.uppercase).tracking(0.8) 调用处加
    ///   - Photos 真版 sidebar section header 风格
    ///   字号 11pt 来自 L402 注释: "跟 section header 11pt semibold (sidebarSectionHeader) 形成 2pt 字号差"
    /// V6.97.0 test-fix: 补 static let 定义 (V6.78 注释里提及, V6.95.4 重构时漏了)
    static let sidebarSectionHeader = Font.caption2.weight(.semibold)
    /// V6.78 NEW: 沉浸式视图索引计数 (ImmersivePhotoView "1 / 5") 配套小号等宽数字
    ///   - 22pt (跟 detailCount 同号) + monospacedDigit()——翻页数字不抖
    ///   - 区别于 immersiveCount (44pt) 的"翻页箭头"图标
    ///   字号 22pt 来自 L323 注释: "沉浸式视图索引计数"
    /// V6.97.0 test-fix: 补 static let 定义
    static let immersiveIndexMono = Font.title2.monospacedDigit()
    /// V6.78 NEW: 沉浸式视图"翻页箭头"图标 — 44pt
    ///   - 区别于 immersiveIndexMono (22pt) 数字
    ///   字号 44pt 来自 L323/L374 注释
    /// V6.97.0 test-fix: 补 static let 定义
    static let immersiveCount = Font.system(size: 44, weight: .light)
    /// V6.78 NEW: 整页 hero icon (SettingsView 缩略图 slider 实时预览) — 100pt
    ///   - 100pt SF Symbol "photo" + scaleEffect 0.3..1.0 模拟缩略图大小
    ///   字号 100pt 来自 L325 注释: "SettingsView 缩略图大小 slider 实时预览图标"
    /// V6.97.0 test-fix: 补 static let 定义
    static let thumbnailPreview = Font.system(size: 100, weight: .light)
    /// V6.78 NEW: 整页 hero icon (Onboarding 3-card 主图标) — 64pt
    ///   - 比 emptyStateIcon (60) 略大
    ///   字号 64pt 来自 L327 注释: "Onboarding 3-card 主图标"
    /// V6.97.0 test-fix: 补 static let 定义
    static let heroIcon = Font.system(size: 64, weight: .light)
    /// Form/sheet 标题 (SmartFolderCreateSheet "新建智能文件夹" 等)
    ///   用 .title2（22pt macOS 默认）替代写死的 20pt——响应 Dynamic Type
    static let formTitle = Font.title2
    /// Monospaced body — 文件名预览 (BatchRenameSheet) 等需要等宽的场景
    ///   跟 captionMono 区别: captionMono 是 11pt 等宽数字, bodyMono 是 13pt 等宽文字
    static let bodyMono = Font.system(.body, design: .monospaced)

/// V6.78: 侧边栏 section header (SidebarView "LIBRARY" / "SMART FOLDERS" 等分类标题)
    ///   V6.40 之前 .system(size: 13, weight: .semibold) 硬编码不响应 Dynamic Type
    ///   V6.95: 改 .caption2.weight(.semibold) (11pt + semibold) + 调用处 .textCase(.uppercase).tracking(0.8)
    ///   Photos 真版 sidebar section header 风格 — 11pt semibold uppercase + 字间距 0.8pt
    ///   字号更小 + 全大写 + tracking 让 section 跟 row 视觉层级清晰拉开

    /// V6.78: 侧边栏 count 数字 (SidebarView "5 张" / "12 个" 等分类计数)
    ///   V6.95: 改 .caption (12pt regular) — 跟新 section header 11pt 形成 1pt 字号差
    ///   V6.40 之前 .system(size: 13) 硬编码不响应 Dynamic Type
    ///   改 .footnote → .caption (V6.95) — macOS caption (12pt) 默认 regular, 自动响应 Dynamic Type
    ///   调用处 .formatted(.number) 千分位 (V6.95 D)
    static let sidebarCount = Font.caption

    /// V6.78: Toolbar badge 数字 (V6.73 ⓘ 红点 / filter active badge 等)
    ///   V6.73 之前 .system(size: 10) 硬编码不响应 Dynamic Type
    ///   改 .caption2 — macOS caption2 (11pt) 默认 regular, 自动响应 Dynamic Type
    ///   跟 Photos 真版 toolbar badge 风格对齐
    static let badge = Font.caption2

    /// V6.78: Sidebar row icon (SidebarRow SF Symbol icon)
    ///   V5.45 之前 .system(size: SidebarStyle.iconSize) 硬编码不响应 Dynamic Type
    ///   改 .body — macOS body (13pt) 默认 regular, 自动响应 Dynamic Type
    static let sidebarIcon = Font.body

    /// V6.63 (P5.1) + V6.95.19 (V-6 P0 T4): EmptyStateView 圆形 backdrop 内 icon (V6.61 polish 加)
    ///   48pt + light weight — 在 100pt 圆形内居中, Photos.app Sonoma+ 风格空状态视觉锤
    ///   V6.95.19: 56→48 (跟圆形 120→100 同步缩)
    ///   之前 56/120 偏大, 紧贴 panel 边缘时显"撑满"; 现在 48/100 更 sutil
    ///   跟 heroIcon (64) 同族但更紧凑 (跟圆形 backdrop 大小匹配)
    static let heroBackdropIcon = Font.system(size: 48, weight: .light)

    // V6.95.30 (polish P0-3 残部): ImmersivePhotoView chrome 浮层 5 个新 token
    //   之前 6 处 .font(.system(size:N, weight:.X)) 字面量散落 chrome 文字/icon
    //   polish plan P0-3 原文: '保留几个例外: ... token 未覆盖的, 加新 token'
    //   这 5 个是 chrome 浮层专用, 跟 main UI 字号体系区分, 跟 immersiveCount (44pt) / immersiveIndexMono (22pt) 同族

    /// chrome 浮层文件名 (ImmersivePhotoView 顶部 filename preview)
    ///   13pt regular — 跟 .body 同 size, 但 weight 明确 regular (避免 bold 误用)
    static let chromeFileName = Font.system(size: 13, weight: .regular)

    /// chrome 浮层 close icon (ImmersivePhotoView 顶部 xmark)
    ///   12pt semibold — xmark 9pt 偏小, 12pt 是 Photos 真版 chrome close icon
    ///   semibold 视觉锤强, 跟 24pt hover 背景配 (LayoutMetrics.iconMd)
    static let chromeCloseIcon = Font.system(size: 12, weight: .semibold)

    /// chrome 浮层 chevron (ImmersivePhotoView 底部 prev/next 翻页)
    ///   14pt semibold — 跟 chrome 28pt hover 背景 (LayoutMetrics.iconLg) 配
    ///   12pt 偏小, 18pt 偏大, 14pt 是 macOS Photos 翻页 chevron 实际尺寸
    static let chromeChevron = Font.system(size: 14, weight: .semibold)

    /// chrome 浮层索引 (ImmersivePhotoView '1 / 5' 计数)
    ///   13pt semibold + rounded + monospacedDigit — 翻页时数字宽度不抖
    ///   跟 immersiveIndexMono (22pt) / immersiveCount (44pt) 同族, 13pt 居中 (chrome 小号)
    static let chromeIndex = Font.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()

    /// chrome 浮层大岛 button icon (ImmersivePhotoView 56x56 浮岛 button)
    ///   18pt semibold — 跟 56x56 浮岛 (Photos 真版) 配
    ///   16pt 偏小, 20pt 偏大, 18pt 是 Photos 真版 56pt button icon 实际尺寸
    static let chromeIslandIcon = Font.system(size: 18, weight: .semibold)

    /// 段头折叠 chevron (DateSectionHeader 12x12 折叠按钮)
    ///   9pt semibold — 段头最小视觉元素, 不抢 label/count 视觉权重
    ///   跟 section header 11pt semibold (sidebarSectionHeader) 形成 2pt 字号差, 视觉层级清晰
    static let sectionChevron = Font.system(size: 9, weight: .semibold)
}

