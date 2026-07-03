//
//  PhotoToolbarSelection.swift
//  ImageGallery
//
//  V6.143 (UI refactor 6/?): MainSplitView toolbar 拆 4 file 之一
//  原位置 MainSplitView.swift L325-395 (71 行)
//  1 @ToolbarContentBuilder func: selectionSection
//  V6.95.16.14: 选择操作 (.automatic) — 导出/删除/预览
//  跟 V6.128 / V6.141 / V6.142 范式一致 (抽 extension 到独立 file, 全 file 迁移 0 业务代码改动)
//
//  V6.96.34 (P0 toolbar style system): delete button 改 Button(role: .destructive) + 删 3 冗余 .font
//   之前: 3 个 button 写 .font(.system(size: LayoutMetrics.toolbarIcon)) 是 dead code (ToolbarButtonStyle 覆盖)
//     V6.96.29 (P2-13) 注释 "idle 态直接 .red" 实际显示 .primary (被 ToolbarButtonStyle 内部 .foregroundStyle 覆盖)
//   改: 删 3 个冗余 .font, delete button 改 Button(role: .destructive) 走 native role 路径
//     ToolbarButtonStyle.makeBody 内部读 Configuration.role, destructive 时 idle 走 .red 视觉锤
//   0 业务逻辑改动, 0 行为变化 (delete 视觉从 .primary 改 .red, 修 V6.96.29 注释 bug)
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func selectionSection() -> some ToolbarContent {
        // V6.96.14 (bug fix): 撤销 V6.96.9 (P0-1) "selectionEmpty 时整段消失" 改造
        //   之前 V6.96.9: 整段 if !selectionEmpty { ... } 包裹, 未选时 toolbar 看不到快速查看/删除
        //   bug: 用户启动 app 看到 toolbar 极简, 找不到"快速查看"和"删除"功能
        //     selectionEmpty 是默认状态 — 用户没意识到要选中照片才能看到 button
        //     macOS Photos 选中的语义隐式, 用户首次用"以为按钮没了"反馈强烈
        //   Photos 真版是"整段消失", 但 Photos 用户习惯先选中后操作, 流失影响小
        //   我们 app 用户多 workflow = 选中 → 立刻操作, 但 button 消失是 UX 断层
        //   修: 改回 V6.95 范式 — 3 button 始终可见, selectionEmpty 时 disabled 灰化
        //     - ToolbarButtonStyle (L66-141) 已支持 disabled 视觉 (0.4 opacity + 0 bg)
        //     - 启动 toolbar 看到完整 7 button, 选中后变可点 — 视觉一致, "功能永远在那"
        //     - 跟 Finder 真版 toolbar 范式一致 (Finder trash button 永远可见, 无选时灰)
        //     - 视觉对比: 之前 (启动极简/选中出现) vs 现在 (启动全显/灰化)
        //   行为保留:
        //     - 快捷键 ⌘E/⌫/Space 仍走 onExport/onDelete/onQuickLook, 0 冲突
        //     - 预览 button 仍 .disabled(!selectionSingle) — 多选时不能 QuickLook
        //     - 导出/删除 button .disabled(selectionEmpty) — 必须有选中
        // V6.266 (P1 toolbar 视觉分组): selection 段改 ToolbarItemGroup(.primaryAction)
        //   之前: ToolbarItem(.automatic) — SwiftUI 0 grouped background, 段间走 native 8pt gap 视觉分组弱
        //   Photos 真版 (macOS Sonoma+): .primaryAction placement 段 SwiftUI 系统自动加 grouped compact
        //     background (圆角矩形框) — 跟 share/heart/import 段 1:1 视觉分组
        //   改: ToolbarItem(.automatic) → ToolbarItemGroup(.primaryAction) — SwiftUI 自动加圆角矩形
        //     视觉: [export] [delete] 圆角矩形 grouped background 1 cluster, 跟 share/heart/import 1:1
        //   0 业务代码改动, 0 HStack(spacing: 4) 改
        // V6.96.11.1: 4pt cluster 内紧 (跟 Photos 真版 cluster 1:1)
        // V6.282 (P1 toolbar 视觉分组续): selection 段 .primaryAction → .automatic + .toolbarSoloCluster()
        //   之前 V6.266: 8 段全 .primaryAction, SwiftUI 系统聚 1 个大圆角矩形 (截图 2026-07-03 17:39)
        //   修: 单 button 1 圆角矩形, 8 段每段独立 cluster
        ToolbarItem(placement: .automatic) {
            HStack(spacing: 4) {
                Button { toolbarActions.onExport() } label: {
                    // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                    // V6.262.4 (P1 视觉锤续): export icon 改 tray.and.arrow.down
                    //   之前: squareAndArrowUp (= Photos 真版 share 范式, 但业务不同 — 我们的 onExport
                    //     走 batchExport → NSOpenPanel 选目录复制原图, 不是 system share sheet)
                    //   现在: tray.and.arrow.down (SF Symbol "export to disk", 跟 batchExport 业务一致)
                    //   0 撞 import button: import 是 squareAndArrowDown (arrow down 入库), export 是
                    //     tray.and.arrow.down (tray + down, 导到磁盘) — 视觉区分清晰
                    //   0 业务改动, 0 name/label 改动 (onExport/batchExport/Copy.toolbarExportLabel 保留)
                    //   跟 V6.262.3 #5 trash.fill 视觉锤同范式 (改 icon 不改业务)
                    Label(Copy.toolbarExportLabel, systemImage: "tray.and.arrow.down")
                }
                .toolbarSymbolButton()
                .toolbarSoloCluster()
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "导出选中照片")
                .accessibilityLabel(Copy.a11yToolbarExport)
            }
        }
        // V6.267: delete 抽到独立 deleteSection() (toolbarContent 装配层)
        //   之前 V6.266: selection 段 (export+delete) 1 cluster 2 button 圆角矩形
        //   现在: 拆 selection 段 (export) 1 button 圆角矩形 + delete 1 button 独立圆角矩形
        //   满足用户 "导入、删除一组、- +一组" 需求 — 段间 8pt native SwiftUI gap, 段内 1 button 圆角矩形
        //   视觉: [export grouped] [delete grouped] [preview grouped] [zoom - + grouped] [filter sort view mode grouped] [more grouped] [import grouped]
        //   跟 Photos 真版 1:1 — Photos 真版 toolbar delete button 跟 share/import 同段 (.primaryAction) 但
        //     独立 1 button 段 (不放 1 cluster 多 button 段)
    }
}
