//
//  FilterUnifiedPopoverController+Lifecycle.swift
//  ImageGallery
//
//  V6.157.2: 抽 init + 视图生命周期 段 → 独立 file
//    - 段 5 (init): init(filterState:) + required init?(coder:) — 创建时设状态
//    - 段 6 (视图生命周期): 138 行最大段 — loadView + 4 section 创建 + checkButtons/shapeButtons/ratingRows 构建
//      + toggleSection/expandSection/collapseSection/selectShape/selectRating 业务
//      + updateSectionHeaderCounts + updatePopoverSize
//    - 跟 V6.156 / V6.157.1 范式一致: 纯 class extension 段抽到独立 file
//    - 主 file 223 → 77 (-146 行, -65%)
//    - 业务 0 改动, 引用方 init / loadView / toggleSection 不变
//

import AppKit

extension FilterUnifiedPopoverController {
    // V6.169.17: init(filterState:) 从 +Lifecycle 搬主 file (Swift 禁止 extension designated init, V6.157.2 漏修)
    //   跟 V6.169.16 Settings+Init 修法同范式
    //   required init?(coder:) 保留 (extension convenience init 合法, NSViewController 子类惯用)


    required init?(coder: NSCoder) { fatalError("not implemented") }

    // MARK: - 视图生命周期

    override func loadView() {
        // V5.2 范式：container → visualEffect → outerScroll → outerStack
        //   整体 popover 可滚 (maxHeight 600pt 兜底)
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let visualEffect = NSVisualEffectView.popoverHost()
        visualEffect.translatesAutoresizingMaskIntoConstraints = false

        // header (title + clear)
        let headerLabel = NSTextField(labelWithString: Copy.filter)
        headerLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        headerLabel.textColor = .labelColor
        headerLabel.translatesAutoresizingMaskIntoConstraints = false

        let clearButton = NSButton(title: Copy.filterPopoverClear, target: self, action: #selector(handleClearTapped))
        clearButton.bezelStyle = .recessed
        clearButton.controlSize = .small
        clearButton.font = NSFont.systemFont(ofSize: 11)
        clearButton.isBordered = false
        clearButton.contentTintColor = .tertiaryLabelColor
        clearButton.translatesAutoresizingMaskIntoConstraints = false

        let headerStack = NSStackView(views: [headerLabel, clearButton])
        headerStack.orientation = .horizontal
        headerStack.distribution = .fill
        headerStack.alignment = .centerY
        headerStack.spacing = 8
        headerStack.translatesAutoresizingMaskIntoConstraints = false

        // 4 section 创建
        let outerStack = NSStackView()
        outerStack.orientation = .vertical
        outerStack.alignment = .leading
        outerStack.spacing = Self.sectionSpacing
        outerStack.translatesAutoresizingMaskIntoConstraints = false

        for category in FilterCategory.allCases {
            // 1. section header: 复用 CategoryRowView (icon + 标题 + count + chevron)
            let row = CategoryRowView(category: category)
            // V5.63-1: 点击 header → toggle expand (替代原 "→ 子 popover")
            row.onTap = { [weak self] in
                self?.toggleSection(category)
            }
            categoryRows[category] = row
            outerStack.addArrangedSubview(row)

            // 2. section content (initially hidden, show if expanded)
            let content = makeSectionContent(for: category)
            content.translatesAutoresizingMaskIntoConstraints = false
            outerStack.addArrangedSubview(content)
            // V5.63-1: 高度约束由内容决定, visibility = .visible / .collapsed
            //   NSStackView 配合 NSView.isHidden——.isHidden true 时自动从 layout 移除
            content.isHidden = (category != expandedSection)
            sectionContents[category] = content

            // V5.63-2: 1pt 分隔线 (V5.63-1 创建但未加入, dead code)——加入 outerStack
            let separator = NSBox()
            separator.boxType = .separator
            separator.translatesAutoresizingMaskIntoConstraints = false
            // separator 加在 row 后, content 前——让所有 section 间有视觉分隔
            outerStack.addArrangedSubview(separator)
            sectionSeparators[category] = separator
        }

        // header + outerStack
        let contentStack = NSStackView(views: [headerStack, outerStack])
        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 6
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        // V5.63-1: 外层 NSScrollView——maxHeight 600pt 兜底
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        // V5.63-2: contentInsets.right = 15 给 scroller 留专属区——防止 chevron 被遮挡
        scrollView.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: Self.scrollerInset)
        scrollView.documentView = contentStack
        self.scrollView = scrollView  // V5.63-2: 存引用, viewDidLayout 直接用

        visualEffect.addSubview(scrollView)
        container.addSubview(visualEffect)
        self.view = container

        // 三层约束
        NSLayoutConstraint.activate([
            // 1. visualEffect 撑满 container
            visualEffect.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            visualEffect.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            visualEffect.topAnchor.constraint(equalTo: container.topAnchor),
            visualEffect.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            // 2. scrollView 在 visualEffect 内 12pt padding
            scrollView.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor, constant: Self.outerPadding),
            scrollView.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor, constant: -Self.outerPadding),
            scrollView.topAnchor.constraint(equalTo: visualEffect.topAnchor, constant: Self.outerPadding),
            scrollView.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor, constant: -Self.outerPadding),
            // 3. contentStack 撑满 contentView (排除 scroller 区)——contentInsets 算入
            //   V5.63-2: 改 equalTo: scrollView.contentView.widthAnchor——之前 equalTo: scrollView.widthAnchor 让 contentStack 撑满 scrollView 整个 256pt 宽, chevron 在 scroller 区下面
            //   现在 contentStack = 256 - 15 = 241pt, chevron 在 x=229..238 可见区
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentView.trailingAnchor),
            contentStack.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            contentStack.widthAnchor.constraint(equalTo: scrollView.contentView.widthAnchor),
            // 4. maxHeight 兜底
            scrollView.heightAnchor.constraint(lessThanOrEqualToConstant: Self.maxHeight - 2 * Self.outerPadding)
        ])
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        // V5.63-2: 高度按内容 (header + 展开 section 高度) + padding
        //   存了 scrollView 引用, 直接读 documentView.fittingSize.height
        //   不再依赖 view.subviews.first?.subviews.first 链 (脆弱, 任何 layer 顺序变会失败)
        // V5.67: 抽 updatePopoverSize()——viewDidLayout 不一定在 isHidden 变化时触发
        //   (NSPopover 大小不依赖 viewDidLayout, 靠 preferredContentSize), toggle 后显式调
        updatePopoverSize()
    }

    /// V5.67 NEW: 显式重算 popover 高度——toggle section (expand/collapse) 末尾调
    ///   不依赖 viewDidLayout 副作用. 强制 layoutSubtreeIfNeeded 后读 fittingSize
    ///   (contentStack 在 outerStack 内, outerStack 在 scrollView.documentView 内)
    func updatePopoverSize() {
        guard isViewLoaded else { return }
        view.layoutSubtreeIfNeeded()  // V5.67: 强制 layout, fittingSize 反映最新 isHidden 状态
        let contentHeight = scrollView?.documentView?.fittingSize.height ?? 0
        let totalHeight = min(contentHeight + 2 * Self.outerPadding, Self.maxHeight)
        preferredContentSize = NSSize(
            width: Self.preferredWidth,
            height: totalHeight
        )
    }}
