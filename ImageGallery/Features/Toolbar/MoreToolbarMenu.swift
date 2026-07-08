//
//  MoreToolbarMenu.swift
//  ImageGallery
//
//  V6.271 (UI refactor 14/?): 拆 moreMenuSection → MoreToolbarMenu.swift
//    原位置 ImageGallery/Views/Layout/Toolbar/ImportToolbarButton.swift L141-189 (49 行)
//    跟 V6.143 拆 4 file / V6.150 拆 MainSplitToolbar 4 file 范式一致
//    - 拆 1 个 @ToolbarContentBuilder func 跨 file 抽
//    - 范式: 头加 extension MainSplitView { ... }, 段只含 func (含 @ToolbarContentBuilder + 闭合 }),
//            段末尾 } 同时关闭 func 和 extension (跟 V6.126.2 修法 2 一致)
//
//  关联字段:
//    - 调用方: PhotoToolbarView.swift (toolbarContent 装配) — L24 moreMenuSection()
//    - 行为依赖: ToolbarAction.onRotateLeft / onRotateRight / onRevealInFinder / onMarkup
//      (Toolbar/PhotoToolbarView.swift → ContentView+MainSplitPane.swift:35 注入)
//    - selectionEmpty: MainSplitView @State property (V6.143 抽 file 漏改 internal V6.154 修)
//    - ImportToolbarButton.swift: V6.289 整个 file 删 (工具栏 100% 无 import UI)
//
//  V6.96.15 (P0-3): moreMenuSection — Photos 真版 toolbar 最右 ... 菜单
//    4 个操作: 旋转 (左/右) / 在 Finder 中显示 / 标注
//    视觉: Menu button 用 IconNames.ellipsisCircle, 点击展开 NSMenu
//    跟 Photos 真版 toolbar 末尾 ellipsis 菜单范式一致
//
//  V6.96.26 (P2-10 polish): more menu button 加 .symbolEffect(.bounce.down) 视觉锤
//    之前: more menu 0 视觉锤, button 0 动画, .help 只有 "更多操作"
//    改: 加 .symbolEffect(.bounce.down, options: .nonRepeating) — SwiftUI 首次 redraw 触发 1 次 bounce
//    0 频繁 bounce (Menu button 不会频繁 redraw)
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func moreMenuSection() -> some ToolbarContent {
        ToolbarItem(id: "imageGallery.more", placement: .automatic) {
            Menu {
                Button {
                    toolbarActions.onRotateLeft()
                } label: {
                    Label(Copy.toolbarRotateLeftLabel, systemImage: IconNames.rotateLeft)
                }
                .disabled(selectionEmpty)
                Button {
                    toolbarActions.onRotateRight()
                } label: {
                    Label(Copy.toolbarRotateRightLabel, systemImage: IconNames.rotateRight)
                }
                .disabled(selectionEmpty)
                Divider()
                Button {
                    toolbarActions.onRevealInFinder()
                } label: {
                    Label(Copy.revealInFinder, systemImage: IconNames.folder)
                }
                .disabled(selectionEmpty)
                Divider()
                Button {
                    toolbarActions.onMarkup()
                } label: {
                    Label(Copy.toolbarMarkupLabel, systemImage: IconNames.pencilTipCropCircle)
                }
                .disabled(selectionEmpty)
            } label: {
                Label(Copy.toolbarMoreLabel, systemImage: IconNames.ellipsisCircle)
                    .toolbarMenuButton()
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .disabled(selectionEmpty)
            .focusable()
            .focusEffectDisabled(false)
            .help(selectionEmpty ? Copy.toolbarRequiresSelection : Copy.toolbarMoreHelp)
            .accessibilityLabel(Copy.a11yToolbarMore)
        }
    }
}
