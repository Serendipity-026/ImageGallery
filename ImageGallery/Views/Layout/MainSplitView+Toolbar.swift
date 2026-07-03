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
    func toolbarContent() -> some ToolbarContent {
        // V6.96.x.1 (UI refactor 12/?): navigation 段抽 MainSplitView+Navigation.swift
        //   原 3 ToolbarItem (sidebar toggle + back/forward HStack + nav→selection Divider)
        //   合并成 1 个 navigationSection() 调用 — 顶层 items 从 13 降到 2
        navigationSection()
        // V6.264 (P1 toolbar 视觉分组续): selection 段 (export+delete) 1 cluster 4pt 紧贴
        selectionSection()
        // V6.264: selection 段 ↔ preview 段间 visible Divider (.automatic 跟 V6.96.7 既有段间 Divider 范式一致)
        //   之前 V6.262.1 删了 selection↔zoom 1pt×18pt Divider, 但 V6.264 拆出 preview 段后需要新 Divider
        //   视觉: [export] [delete] | [preview] — 2 cluster 视觉分组
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        previewSection()
        // V6.262.1 (P0 #2 zoom 段去 Divider): 删 selection↔zoom 1pt×18pt Divider
        //   之前 V6.96.7: 加 Divider 让 zoom 段独立 cluster
        //   重新对比 Photos 真版 macOS Sonoma+ (2026-07-03 截图实测):
        //     Photos toolbar 视觉: [selection (share/delete/eye)] | 紧贴 [zoom (-/+)] | Divider | [filter/view]
        //     zoom 段是 selection 段 cluster 的一部分, 中间没 visible Divider
        //     段内 1pt×14pt Divider 已经在 [-]/[+] 中间 (layoutSection 内部 HStack Divider) 视觉分组
        //   改: 删 selection↔zoom 的 1pt×18pt Divider, zoom 段紧贴 selection 段
        //     - Photos 真版 1:1 范式
        //     - 视觉密度更紧凑, 16 button 排列更自然
        //   0 业务代码改动 (zoom 行为 0 改, segment separator 视觉规范 0 改)
        // V6.96.4: zoom 段移到 filter 段前面 — 视觉顺序: 选择 (左) → 缩放 (中左) → 视图 (中) → 导入 (右)
        layoutSection()
        // V6.264 (P1 toolbar 视觉分组续): 删 zoom↔filter 1pt×18pt Divider
        //   之前 V6.96.7: zoom 跟 filter 中间加 visible Divider 视觉分组
        //   跟 V6.262.1 (P0 #2) 删 selection↔zoom Divider 守则一致 — 段间 native 8pt SwiftUI segment gap
        //   Photos 真版 (macOS Sonoma+) 实测: 段间 0 visible Divider, 全部走 native segment gap
        //   删 Divider 让 toolbarContent 顶层 element 9 + 2 (preview Divider + previewSection) = 11 → 10
        //     满足 @ToolbarContentBuilder buildBlock 0-10 限制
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
