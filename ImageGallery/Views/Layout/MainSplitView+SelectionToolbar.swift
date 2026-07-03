//
//  MainSplitView+SelectionToolbar.swift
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
        ToolbarItem(placement: .automatic) {
            // 2026-06-29 P0-B2: 3 button 合并单 ToolbarItemGroup, 内 HStack 紧贴
            //   之前: 3 个独立 ToolbarItemGroup(.automatic), SwiftUI 自动加 segment gap (~8pt), 视觉"散"
            //   修后: 单 group + HStack 紧贴, 7 button 视觉紧凑 — Photos 真版 toolbar cluster 范式
            // V6.96.11 (P1-2 polish): 4pt → 6pt (呼吸感)
            //   当时认为 4pt 在 28pt button frame 下太贴
            // V6.96.11.1 (P2-12 follow-up): 6pt → 4pt (cluster 内紧, cluster 间 8pt)
            //   之前 6pt 跟段间 native 8pt gap 反向 — selection 段内 6pt, 段间 8pt
            //   视觉: 段内 6pt + 段间 8pt (含 1pt Divider) = 段内比段间还贴
            //   Photos 真版测量: cluster 内 4pt, cluster 间 12pt (含 1pt Divider) — 段间 >> 段内
            //   改: 4pt — 视觉 cluster 内紧, 段间 1pt Divider 8pt 视觉清晰分组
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
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "导出选中照片")
                .accessibilityLabel(Copy.a11yToolbarExport)
                // V6.96.34: delete button 改 Button(role: .destructive) — 走 native destructive role 路径
                //   ToolbarButtonStyle.makeBody 内部读 Configuration.role, role == .destructive 时 idle 走 .red
                //   之前 V6.96.29 (P2-13): 写 .foregroundStyle(.red) 在 Button label 内部, 被 ToolbarButtonStyle 覆盖
                //     注释 "idle 态直接 .red" 实际显示 .primary (覆盖后), 这是 V6.96.29 注释 bug
                //   修: 改 Button(role: .destructive), SwiftUI Configuration.role 拿 role, ToolbarButtonStyle 内部 .red
                //     跟 V6.96.10 import cancel button (也改 .destructive role) 范式统一
                //   视觉对比: 之前 (trash 走 .primary, 跟 export/quicklook 同色) -> 现在 (trash idle 走 .red, 视觉锤强)
                Button(role: .destructive) { toolbarActions.onDelete() } label: {
                    // V6.262.3 (P1 #5 toolbar Photos 真版 1:1): trash 改 trash.fill 视觉锤
                    //   Photos 真版 selection 段 delete button 用 trash.fill (实心, destructive role 加成)
                    //   之前 IconNames.trash = "trash" (线框) — 跟 Photos 视觉 0:1
                    //   单独写 systemName 不改 IconNames — sidebar/DetailView/TrashDetailView 等 7 处保持 trash 线框
                    //   (跟 Photos 真版 sidebar trash row 用线框一致)
                    Label(Copy.toolbarDeleteLabel, systemImage: "trash.fill")
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "删除选中照片")
                .accessibilityLabel(Copy.a11yToolbarDelete)
            }
        }
        // V6.263 (P1 toolbar 视觉分组): (export+delete) 段 ↔ (preview) 段间 visible Divider
        //   Photos 真版: selection 段内 cluster 2 个 (delete+share) / (eye) 中间有 1pt vertical Divider
        //   视觉: [export] [delete] | [preview] — 1pt×18pt Divider 视觉分组
        //   0 业务代码改动
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
        // V6.263 (P1 toolbar 视觉分组): 拆 selection 段 (export+delete+preview) 为 2 段
        //   之前: 1 ToolbarItem HStack(spacing: 4) 装 3 button — export+delete+preview 视觉 1 cluster
        //   现在: 拆 (export+delete) 段 + preview 段 — Photos 真版 selection 段 2 cluster 范式
        //     - cluster 1: (export+delete) 2 button 4pt 紧贴
        //     - cluster 2: (preview) 1 button 独立 段
        //     - 段间 1pt×18pt Divider (toolbarContent 装配层)
        //   视觉: [export] [delete] | [preview] — 跟 Photos 真版 selection 段 2 cluster 1:1
        //   0 业务代码改动
        ToolbarItem(placement: .automatic) {
            // V6.96.8 (P0-1): 预览 icon "eye" → "eye.fill"
            //   macOS QuickLook 真版用 eye.fill (fill = "已查看" 状态)
            //   outline 是 "未查看" — 用在 QuickLook 上下文语义错位
            // V6.96.14: 预览 button 改 selectionEmpty 时也 disabled (跟导出/删除同步)
            //   之前只 .disabled(!selectionSingle) — 0 选时 selectionSingle 是 false, 实际已经 disabled
            //   显式 .disabled(selectionEmpty || !selectionSingle) 让 disabled 条件一目了然
            // V6.263: preview 段独立 1 ToolbarItem — 视觉 1 段, 段间 Divider 分组
            Button { toolbarActions.onQuickLook() } label: {
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                Label(Copy.toolbarPreviewLabel, systemImage: IconNames.eyeFill)
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty || !selectionSingle)
            .help(selectionEmpty ? "请先选中照片" : !selectionSingle ? "只能预览单张照片" : "快速查看 (空格)")
            .accessibilityLabel(Copy.a11yToolbarPreview)
        }
    }
}
