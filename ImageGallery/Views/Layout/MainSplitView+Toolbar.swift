//
//  MainSplitView+Toolbar.swift
//  ImageGallery
//
//  V6.126.2: 抽 toolbarContent (V6.95.12 toolbar 装配 — 6 section + 3 visible Divider) 到独立 file
//    跟 V6.119-125 范式平行 — extension 跨 file 抽 func 范式 (跟 V6.124 bodyContent 同 pattern)
//    0 业务改动, 1 @ToolbarContentBuilder func 抽走
//    范式: header 加 extension MainSplitView { ... }, 抽段只含 func (含 @ToolbarContentBuilder + 闭合 }),
//          段末尾 } 同时关闭 func 和 extension (跟 V6.123.1 修法 2 一致)
//
//  关联字段:
//    - 6 个 section func 都在 9 个 extension file 抽走了 (V6.143 完成的):
//      navigationSection / selectionSection / layoutSection / filterSection /
//      moreMenuSection / progressSection / importSection
//    - 3 个 visible Divider inline (Photos 风格 segment separator, V6.96.7 / V6.96.20 引入)
//
import Foundation
import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        // V6.96.x.1 (UI refactor 12/?): navigation 段抽 MainSplitView+Navigation.swift
        //   原 3 ToolbarItem (sidebar toggle + back/forward HStack + nav→selection Divider)
        //   合并成 1 个 navigationSection() 调用 — 顶层 items 从 13 降到 2
        navigationSection()
        selectionSection()
        // V6.96.7: 在 selection 跟 zoom 中间插 visible 1pt × 18pt Divider (系统级 segment separator)
        //   之前 V6.96.5 用 16pt Color.clear spacer 强制切段,但所有 .automatic 段视觉上还是"1 大组"
        //   SwiftUI macOS 限制: 同 placement 的 ToolbarItem 视觉上连续,8pt native gap 不够"段感"
        //   改: visible Divider 1pt × 18pt (跟 macOS 真版 toolbar segment separator 视觉一致)
        //   段间 8pt + Divider 1pt + 8pt = 17pt 视觉距离 (segment separator 标准)
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        // V6.96.4: zoom 段移到 filter 段前面 — 视觉顺序: 选择 (左) → 缩放 (中左) → 视图 (中) → 导入 (右)
        // V6.96.7: 在 zoom 跟 filter 中间也插 visible 1pt × 18pt Divider (跟 selection ↔ zoom 一致)
        //   视觉: [selection]  |  [zoom]  |  [filter]  [import]
        //              ^^^        ^^^         ^^^
        //         segment sep  segment sep  cluster (3 btn native 8pt gap)
        layoutSection()
        // V6.96.7: zoom 跟 filter 中间 visible Divider
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        filterSection()
        // V6.96.15 (P0-3): moreMenuSection — Photos 真版 toolbar 最右 ... 菜单
        //   Photos 真版: toolbar 末尾有 ellipsis.circle Menu button,装未暴露的操作
        //   我们这里: 4 个操作 — 旋转/在 Finder 中显示/标注/添加标签
        //   视觉: Menu button 用 systemImage: "ellipsis.circle",点击展开 menu
        //   行为: 走 ToolbarActions.onRevealInFinder / onRotateLeft / onRotateRight
        //         + onMarkup 复用 (跟 V6.94.1 P0 #3 同源)
        // V6.96.20 (P2-4 polish): filter → more menu 段间 visible separator
        //   之前 V6.96.7: filter 段 (筛选/排序/视图) 跟 moreMenu 段 (旋转/显示/标注) 视觉连续
        //     filter 是 "view options" — 改视图本身
        //     more menu 是 "selection actions" — 改选中照片
        //     语义上 2 类操作, 视觉上 1 大组, 跟 Photos 真版 toolbar "5 段视觉边界" 范式不符
        //   改: 在 filter 段后面, moreMenu 段前面插 visible 1pt×18pt Divider
        //     跟 V6.96.7 既有 separator 同款 (.tertiary 0.35 opacity)
        //     视觉: [filter 4 btn] | [more menu] — view options 段 / selection actions 段 边界清晰
        //   性能: 1 frame 0 开销
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        //   selectionEmpty 时 disabled — 跟其他 selection 段 button 一致
        moreMenuSection()
        // V6.95.16.14: progressSection 放在 filterSection 跟 importSection 之间
        progressSection()
        importSection()
    }
}
