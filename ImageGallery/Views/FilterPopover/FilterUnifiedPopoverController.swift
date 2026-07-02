//
//  FilterUnifiedPopoverController.swift
//  ImageGallery
//
//  V5.63-1: 入口重设计——单 popover 4 可折叠 sections
//    替代 V4.84.0 2 级 popover (顶层 4 row + 子 popover 选具体)
//    仿 macOS Photos 1 级 popover 风格——所有选项一目了然, 不用 2 级跳转
//    click-outside 自动关 (V5.62-1 改回 .transient) 就够, 不需要 2 级
//
//  范式：
//    - 1 个 NSStackView 纵向 4 section
//    - 每个 section:
//      - header: 复用 CategoryRowView (icon + 标题 + count + chevron) — 点击 toggle expand
//      - content: 自适应高度的子容器 (folder/tag NSStackView checkboxes, shape 3 icon row, rating 6 star rows)
//    - 默认 folder 展开, 单 section 模式 (accordion) — 一次只 1 section open
//    - 整 popover 高度上限 600pt——超出时外层 NSScrollView 滚动
//    - 280pt 宽 (vs 原 240pt)——给 4 section header 留 padding
//
//  关联:
//    - V5.62-2 实时同步逻辑: updateState 4 个 section 视觉, 保留——但简化 (无需 4 个子 VC, 1 个 VC 管 4 section)
//    - V5.62-1 click-outside 自动关: 沿用 .transient 行为
//

import AppKit

/// V5.63-1: 统一 Filter popover——单窗口 4 可折叠 sections
///   替代 V4.84.0 2 级 popover
///   仿 macOS Photos filter 侧边栏风格——1 级下拉
final class FilterUnifiedPopoverController: NSViewController {


    // MARK: - 数据源

    private var availableFolders: [Folder] = []
    private var availableTags: [Tag] = []

    /// V5.63-1: 由 coordinator 在 makeChildViewController (旧路径) 或 init 时注入
    ///   旧子 popover 接 onStateChange 后通过此 setter 更新内部数据
    func setDataSource(folders: [Folder], tags: [Tag]) {
        self.availableFolders = folders
        self.availableTags = tags
    }


    // MARK: - 状态同步 (V5.62-2 沿用)

    /// V5.62-2: 外部 filterState 变化——实时同步 4 个 section 视觉
    ///   现在 4 section 在 1 个 VC 内——只需 rebuild visual, 无需跨 VC 通讯
    func updateState(_ newState: FilterState) {
        self.filterState = newState
        // folder + tag: checkbox state
        for (id, button) in checkButtons {
            if availableFolders.contains(where: { $0.id == id }) {
                button.state = newState.folders.contains(id) ? .on : .off
            } else if availableTags.contains(where: { $0.id == id }) {
                button.state = newState.tags.contains(id) ? .on : .off
            }
        }
        // shape: segment active 视觉
        for (shape, button) in shapeButtons {
            PopoverItemFactory.applySegmentStyle(
                button,
                isActive: newState.shapes.contains(shape),
                text: nil,
                symbolName: shape.icon,
                iconSize: 22
            )
        }
        // rating: row active
        for (rating, row) in ratingRows {
            row.setActive(rating == newState.minRating)
        }
        // section header count badge 同步
        updateSectionHeaderCounts()
    }

}
