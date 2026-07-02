//
//  CategoryRowView.swift
//  ImageGallery
//
//  V6.141 (CategoryRowView 拆分): NSView 子类 1 file 拆 4 file
//    V6.141.1 → +State.swift (3 func: update + setActive + setExpanded, 59 行)
//    V6.141.2 → +Animation.swift (2 func: animateChevronRotation + applyChevronSymbol, 50 行)
//    V6.141.3 → +Appearance.swift (1 func: updateAppearance, 56 行)
//    V6.141.3 → 主 file 收口 — 头注释 + 关联字段
//
//  V4.83.0 NEW: 顶层 FilterPopover 4 类别行视图 (FilterPopover 拆 2 层 popover 重构)
//  V5.9: 三态视觉锤 (macOS Photos 选中风格: hover / active / has-filter via count badge)
//    V5.63-2: expanded 态新加——6% accent bg 轻量高亮
//    V5.63-3: 32→40pt 高, 11→10pt count badge 数字
//  V5.68: 改 image swap (不再用 frameCenterRotation 旋转), 改用 chevron.down 系统 symbol 替换
//  V6.95.22 (V-6 P1 T8): 0.18 → 0.20 — 跟 section expand/collapse 时长对齐
//
//  Why NSView 子类 (而非 NSStackView 内嵌 NSButton):
//    - 子 popover 需要 row 作 anchor——NSView 能直接给 popover.show(relativeTo:of:)
//    - 内部结构稳定，外部只需 update(count:summary:) 增量更新
//
//  范式 (跟 V6.119-140 一致): NSView 跨 file extension 抽业务 func 段
//    - stored property / @State 不能跨 file extension (NSView 范式限制)
//    - 业务 func 可以跨 file extension 抽 (跟 SwiftUI View 范式一致)
//
//  主 file 现在: CategoryRowView 头 (stored property + @State + init + 子视图 + 鼠标事件 + Hover 检测)
//    6 业务 func 抽 3 file (3+2+1 业务分组: state / animation / appearance)
//
//  关联字段:
//    - 3 业务 func 段 (CategoryRowView+{State,Animation,Appearance}.swift)
//    - FilterCategory enum (主 file) — 4 类别 (folder / tag / shape / rating)
//    - countBadge / countBadgeBg / backgroundLayer / iconView / titleLabel / chevronView (主 file NSView 子视图)
//    - isActive / isExpanded / isHovered / currentChevronSymbol (主 file 状态)
//    - PopoverStyle.categoryRowCountBadgeOpacity (DesignTokens)
//    - Copy.filterCategoryXxx (i18n, Models/UI/Copy+Storage.swift V6.136.2 抽)
//

import AppKit


/// V4.83.0: 顶层 popover 4 类别入口行视图
///   V5.9: 三态视觉锤（hover / active / has-filter via count badge）
final class CategoryRowView: NSView {
    /// 点击回调——coordinator 接管
    var onTap: (() -> Void)?

    /// 类别标识（folder / tag / shape / rating）——用于子 popover 路由
    let category: FilterCategory

    // MARK: - 状态（V5.9 新增三态视觉）

    /// V5.9: 是否 hover（鼠标在 row 范围内）
    ///   didSet 触发 background/icon/text 颜色更新
    private var isHovered: Bool = false {
        didSet { updateAppearance() }
    }

    /// V5.9: 是否 active（子 popover 打开中 / 子 popover 锚点）
    ///   外部（coordinator）通过 setActive(_:) 切换
    /// V5.14: private(set) 让测试可读
    private(set) var isActive: Bool = false {
        didSet { updateAppearance() }
    }

    /// V5.63-2: 是否 expanded (section 展开状态)——独立于 isActive
    ///   didSet 触发 chevron 旋转 0°→90° 动画 + expand 视觉反馈
    private(set) var isExpanded: Bool = false {
        didSet {
            animateChevronRotation()
            updateAppearance()
        }
    }

    // MARK: - 子视图

    private let backgroundLayer: NSView  // V5.9: 三态背景载体
    private let iconView: NSImageView
    private let titleLabel: NSTextField
    /// V5.14: 从 private 改 internal——测试读 countBadge.stringValue
    let countBadge: NSTextField
    /// V5.14: 从 private 改 internal——测试读 countBadgeBg.isHidden
    let countBadgeBg: NSView
    private let chevronView: NSImageView
    /// V5.68: 当前 chevron symbol——测试可读 (private(set))
    ///   跟踪 isExpanded 状态, 跳过 NSAnimationContext 0.18s 异步
    private(set) var currentChevronSymbol: String = "chevron.right"
    private let mainStack: NSStackView

    // MARK: - init

    init(category: FilterCategory) {
        self.category = category

        // V5.9: 背景层——三态背景颜色承载
        self.backgroundLayer = NSView()
        self.backgroundLayer.wantsLayer = true
        self.backgroundLayer.layer?.cornerRadius = PopoverStyle.itemCornerRadius
        self.backgroundLayer.translatesAutoresizingMaskIntoConstraints = false

        // icon
        self.iconView = NSImageView(image: NSImage(systemSymbolName: category.icon, accessibilityDescription: nil) ?? NSImage())
        self.iconView.imageScaling = .scaleProportionallyDown
        self.iconView.contentTintColor = .secondaryLabelColor
        self.iconView.translatesAutoresizingMaskIntoConstraints = false
        self.iconView.setContentHuggingPriority(.required, for: .horizontal)

        // title
        // V5.63-3: 13pt regular → 14pt medium——section title 字号权重提升, 仿 macOS Photos
        self.titleLabel = NSTextField(labelWithString: category.title)
        self.titleLabel.font = NSFont.systemFont(ofSize: 14, weight: .medium)
        self.titleLabel.textColor = .labelColor
        self.titleLabel.translatesAutoresizingMaskIntoConstraints = false

        // count badge bg (圆角矩形)
        // V5.63-3: 20% → 10% accent——配合整行 4% labelColor tint, 视觉层次:
        //   整行 4% (最弱) > count badge 10% (中等) > active 100% (最强)
        self.countBadgeBg = NSView()
        self.countBadgeBg.wantsLayer = true
        self.countBadgeBg.layer?.cornerRadius = PopoverStyle.categoryRowCountBadgeHeight / 2  // 8pt
        self.countBadgeBg.layer?.backgroundColor = NSColor.controlAccentColor
            .withAlphaComponent(PopoverStyle.categoryRowCountBadgeOpacity).cgColor  // V5.63-3: 0.20 → 0.10
        self.countBadgeBg.translatesAutoresizingMaskIntoConstraints = false

        // count badge text
        // V5.63-3: .semibold → .regular + 字号 11→10pt——Mac 原生感更轻, 不抢 title
        self.countBadge = NSTextField(labelWithString: "0")
        self.countBadge.font = NSFont.systemFont(ofSize: PopoverStyle.categoryRowCountBadgeSize, weight: .regular)
        self.countBadge.textColor = .labelColor
        self.countBadge.alignment = .center
        self.countBadge.translatesAutoresizingMaskIntoConstraints = false

        // chevron
        // V4.95.0: tertiaryLabelColor → secondaryLabelColor——在 transl material 上更明显
        //   之前 tertiaryLabelColor 太弱——截图 11 chevron 几乎不可见
        //   secondaryLabelColor 在 V4.79.0 categoryRowChevronSize 9pt 仍有足够视觉重量
        self.chevronView = NSImageView(image: NSImage(systemSymbolName: "chevron.right", accessibilityDescription: nil) ?? NSImage())
        self.chevronView.imageScaling = .scaleProportionallyDown
        self.chevronView.contentTintColor = .secondaryLabelColor
        self.chevronView.translatesAutoresizingMaskIntoConstraints = false
        self.chevronView.setContentHuggingPriority(.required, for: .horizontal)

        // HStack 装配
        self.mainStack = NSStackView()
        self.mainStack.orientation = .horizontal
        self.mainStack.alignment = .centerY
        self.mainStack.spacing = 8
        self.mainStack.translatesAutoresizingMaskIntoConstraints = false

        super.init(frame: .zero)

        // V5.9: 背景层在最底层——撑满 row
        addSubview(backgroundLayer)
        NSLayoutConstraint.activate([
            backgroundLayer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            backgroundLayer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            backgroundLayer.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            backgroundLayer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2)
        ])

        // count badge: 文字叠在 bg 上
        countBadgeBg.addSubview(countBadge)
        NSLayoutConstraint.activate([
            countBadge.centerXAnchor.constraint(equalTo: countBadgeBg.centerXAnchor),
            countBadge.centerYAnchor.constraint(equalTo: countBadgeBg.centerYAnchor),
            countBadgeBg.heightAnchor.constraint(equalToConstant: PopoverStyle.categoryRowCountBadgeHeight),
            // min width 给数字留点呼吸
            countBadgeBg.widthAnchor.constraint(greaterThanOrEqualToConstant: 22)
        ])

        // icon (固定 15pt) | title (撑满) | count badge (固定宽) | chevron (固定 9pt)
        mainStack.addArrangedSubview(iconView)
        mainStack.addArrangedSubview(titleLabel)
        mainStack.addArrangedSubview(countBadgeBg)
        mainStack.addArrangedSubview(chevronView)
        addSubview(mainStack)
        NSLayoutConstraint.activate([
            mainStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            // V5.67: trailing -12→-18 (3pt buffer)——scroller 出现在 x=241..256 (右侧 15pt)
            //   chevron + count badge 不应重叠 scroller; -18 让 chevron 右边缘在 238, scroller 左边在 241, gap 3pt
            //   V5.63-2 commit message 说 'chevron 12pt 缩进' 但实际未改代码, 现补回
            mainStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            mainStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            self.heightAnchor.constraint(equalToConstant: PopoverStyle.categoryRowHeight)  // 40pt
        ])

        // icon/chevron 固定尺寸
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: PopoverStyle.categoryRowIconSize),
            iconView.heightAnchor.constraint(equalToConstant: PopoverStyle.categoryRowIconSize),
            chevronView.widthAnchor.constraint(equalToConstant: PopoverStyle.categoryRowChevronSize),
            chevronView.heightAnchor.constraint(equalToConstant: PopoverStyle.categoryRowChevronSize)
        ])

        // V5.9: 初始外观（默认态）
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError("not implemented") }




    // MARK: - 鼠标事件

    /// V4.83.0: 整行点击触发 onTap——子 popover 打开逻辑由 coordinator 接管
    override func mouseDown(with event: NSEvent) {
        onTap?()
    }

    /// V4.83.0: 整行可点击——光标变 pointer
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    // MARK: - V5.9: Hover 检测

    /// V5.9: 注册 tracking area——mouseEntered/Exited 触发 isHovered 切换
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }
}

/// V4.83.0: 4 类别枚举
enum FilterCategory: String, CaseIterable {
    case folder, tag, shape, rating

    var title: String {
        switch self {
        case .folder: return Copy.filterCategoryFolder
        case .tag: return Copy.tagLabel
        case .shape: return Copy.filterCategoryShape
        case .rating: return Copy.filterCategoryRating
        }
    }

    var icon: String {
        switch self {
        case .folder: return "folder"
        case .tag: return "tag"
        case .shape: return "rectangle"
        case .rating: return "star"
        }
    }
}
