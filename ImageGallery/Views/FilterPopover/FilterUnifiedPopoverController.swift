//
//  FilterUnifiedPopoverController.swift
//  ImageGallery
//
//  V6.157 拆 3 file (主 file 收口, 49 行):
//    - FilterUnifiedPopoverController.swift (本 file, 49 行): 头 + class FilterUnifiedPopoverController {} 占位 + import AppKit
//    - FilterUnifiedPopoverController+Setup.swift (V6.157.1, 59 行): 段 1-4 (回调+数据+子视图+常量)
//      - onStateChange + filterState + scrollView + 4 section header/content/separator + 4 static let
//    - FilterUnifiedPopoverController+Lifecycle.swift (V6.157.2, 162 行): 段 5-6 (init+视图生命周期 138 行最大段)
//      - init + loadView + 4 section 创建 + checkButtons/shapeButtons/ratingRows 构建
//      - toggleSection/expandSection/collapseSection/selectShape/selectRating 业务
//      - updateSectionHeaderCounts + updatePopoverSize
//    - FilterUnifiedPopoverController+Sync.swift (V6.157.3, 61 行): 段 7-8 (数据源+状态同步)
//      - availableFolders/Tags + setDataSource + updateState (4 section 视觉实时同步)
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
//  V6.157 拆 3 file (3 commit 拆法):
//    V6.157.1: 抽 段 1-4 → +Setup.swift (主 file 265 → 223, -16%)
//    V6.157.2: 抽 段 5-6 → +Lifecycle.swift (主 file 223 → 77, -65%)
//    V6.157.3: 抽 段 7-8 → +Sync.swift (主 file 77 → 49, -36%)
//
//  范式: 纯 class extension 段抽到独立 file, 跟 V6.156 PhotoStats 范式一致
//    0 业务逻辑改动, 0 调用方变化 (FilterUnifiedPopoverController(...) 直接 init OK)
//
import AppKit

/// V5.63-1: 统一 Filter popover——单窗口 4 可折叠 sections
///   替代 V4.84.0 2 级 popover
///   仿 macOS Photos filter 侧边栏风格——1 级下拉
final class FilterUnifiedPopoverController: NSViewController {

}
