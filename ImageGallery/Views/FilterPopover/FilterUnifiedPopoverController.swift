//
//  FilterUnifiedPopoverController.swift
//  ImageGallery
//
//  V6.169.17 收口: 1 init + 8 stored 全搬主类体内 (Swift 禁止 extension stored property / designated init)
//    之前 V6.157 拆 3 file 时漏修, V6.169.17 一次性补 (跟 V6.169.16 Settings+Init / GridViewModel+Sidebar 范式一致)
//    - 8 stored 从 +Setup.swift (6) + +Sync.swift (2) 搬回
//    - 1 init 从 +Lifecycle.swift 搬回
//    - 主 file 49 → 70 行 (+21, 含 V5.63-1 注释 + 10 stored/init 业务)
//
//  V6.157 拆 3 file 起点 (V6.169.17 已部分还原):
//    - FilterUnifiedPopoverController.swift (本 file, 49 行): 头 + class 占位
//    - FilterUnifiedPopoverController+Setup.swift (V6.157.1, 59→53 行): 段 1-4 回调+子视图常量 (filterState / 6 stored 搬主 file)
//    - FilterUnifiedPopoverController+Lifecycle.swift (V6.157.2, 162→159 行): 段 5 视图生命周期 (init 搬主 file, required init 保留)
//    - FilterUnifiedPopoverController+Sync.swift (V6.157.3, 61→58 行): 段 7-8 数据源+状态同步 (2 stored 搬主 file)
//
//  V5.63-1: 入口重设计——单 popover 4 可折叠 sections
//    替代 V4.84.0 2 级 popover (顶层 4 row + 子 popover 选具体)
//    仿 macOS Photos 1 级 popover 风格——所有选项一目了然, 不用 2 级跳转
//    click-outside 自动关 (V5.62-1 改回 .transient) 就够, 不需要 2 级
//
//  范式:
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
/// V6.169.17: 8 stored (categoryRows / checkButtons / shapeButtons / ratingRows / sectionContents / sectionSeparators / availableFolders / availableTags) + 1 init(filterState:) 从 +Setup / +Sync / +Lifecycle 搬回主类体内 (Swift 禁止 extension stored property / designated init, V6.157.1-3 拆 file 时漏修, 跟 V6.169.16 GridViewModel+Sidebar / Settings+Init 修法同范式)
final class FilterUnifiedPopoverController: NSViewController {  // access-scan: ignore nsobject_mainactor_missing AppKit NSViewController 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效 (V6.199.5)
    // V6.169.17: init 必须在主类体内 — 跟 V6.169.16 Settings+Init 范式
    init(filterState: FilterState) {
        self.filterState = filterState
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not implemented") }

    // V6.169.19: 2 stored 从 +Setup 搬回主 file (V6.169.18 漏搬, Xcode 报 stored in extension)
    var onStateChange: ((FilterState) -> Void)?
    // V5.63-2: scrollView 引用——viewDidLayout 用, 替代脆弱的 view.subviews.first?.subviews.first 链
    weak var scrollView: NSScrollView?

    // MARK: - 子视图引用 (V6.169.17: 6 stored 从 +Setup 搬回)
     var categoryRows: [FilterCategory: CategoryRowView] = [:]
    // V5.62-2: button 引用——updateState 同步视觉
     var checkButtons: [UUID: NSButton] = [:]   // folder + tag 共用
     var shapeButtons: [PhotoShape: NSButton] = [:]
     var ratingRows: [Int: RatingRowView] = [:]
    // V5.63-1: 4 个 section content 容器——visibility 通过折叠
     var sectionContents: [FilterCategory: NSView] = [:]
    // V5.63-2: 存 4 个 section separator (1pt 分隔线)
     var sectionSeparators: [FilterCategory: NSBox] = [:]

    // MARK: - 数据源 (V6.169.17: 2 stored 从 +Sync 搬回)
     var availableFolders: [Folder] = []
     var availableTags: [Tag] = []

    // MARK: - 内部状态 (V6.169.17: 2 stored 从 +Setup 搬回)
     var filterState: FilterState
    // V5.63-1: 展开 section 状态——accordion 模式 (单 section 展开)
    // V5.65: 默认 .folder → nil——accordion 范式应全折叠, 用户主动开; private(set) 让测试可读
    internal(set) var expandedSection: FilterCategory? = nil  // V6.220: 改 internal(set) 跟 V6.219 范式
}
