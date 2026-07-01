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
                    Label("导出", systemImage: "square.and.arrow.up")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "导出选中照片")
                .accessibilityLabel(Copy.a11yToolbarExport)
                Button { toolbarActions.onDelete() } label: {
                    // V6.96.29 (P2-13 polish): delete button 加 .foregroundStyle(.red) 视觉锤
                    //   之前: 删除 button 跟其他 button 同色 (跟 .toolbarSymbolButton 一致)
                    //     destructive 操作视觉上跟普通 action 一样, 用户点错风险高
                    //   Photos 真版 (macOS Sonoma+): trash button 在 idle 态是 secondary 色
                    //     hover 时切 .red 视觉锤 (destructive 红色提示)
                    //   我们的实现: idle 态直接 .red — 跟 V6.96.10 import cancel button 同款
                    //     import cancel 是"进行中取消"destructive, 这里 delete 是"删除"destructive
                    //     两类 destructive 操作统一红色, 视觉锤强
                    //   性能: 0 开销 (静态 foregroundStyle)
                    //   注: 不用 .symbolRenderingMode(.multicolor) — Photos 真版 trash icon 是 mono 红
                    Label("删除", systemImage: "trash")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                        .foregroundStyle(.red)
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty)
                .help(selectionEmpty ? "请先选中照片" : "删除选中照片")
                .accessibilityLabel(Copy.a11yToolbarDelete)
                // V6.96.8 (P0-1): 预览 icon "eye" → "eye.fill"
                //   macOS QuickLook 真版用 eye.fill (fill = "已查看" 状态)
                //   outline 是 "未查看" — 用在 QuickLook 上下文语义错位
                // V6.96.14: 预览 button 改 selectionEmpty 时也 disabled (跟导出/删除同步)
                //   之前只 .disabled(!selectionSingle) — 0 选时 selectionSingle 是 false, 实际已经 disabled
                //   显式 .disabled(selectionEmpty || !selectionSingle) 让 disabled 条件一目了然
                Button { toolbarActions.onQuickLook() } label: {
                    Label("预览", systemImage: "eye.fill")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                }
                .toolbarSymbolButton()
                .disabled(selectionEmpty || !selectionSingle)
                .help(selectionEmpty ? "请先选中照片" : !selectionSingle ? "只能预览单张照片" : "快速查看 (空格)")
                .accessibilityLabel(Copy.a11yToolbarPreview)
            }
        }
    }
}
