//
//  PhotoToolbarPreview.swift
//  ImageGallery
//
//  V6.264 (P1 toolbar 视觉分组续): preview 段独立 func — toolbarContent 装配层拆段
//    V6.263 试 selectionSection func 内部拆段 + Divider, 触发 NSToolbarBridge 渲染异常
//      (V6.263: .automatic Divider → closure #7 crash; V6.263.2: .primaryAction Divider → EXC_BAD_ACCESS)
//    V6.264 新方案: selectionSection func 内部 0 拆 (保持 1 cluster (export+delete) 2 button)
//      preview 段独立成 func previewSection, 在 toolbarContent 装配层 selectionSection 之后
//      插 1pt×18pt Divider + previewSection() — 跟现有装配层 Divider (zoom↔filter / filter↔more)
//      范式完全一致, 0 NSToolbarBridge 异常风险
//    视觉: [export] [delete] | [preview] 2 cluster 4pt 紧贴
//    范式: 1 commit 1 polish (跟 V6.262 视觉锤范式一致)
//    0 业务代码改动
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func previewSection() -> some ToolbarContent {
        // V6.266: preview 段 .primaryAction placement — SwiftUI 自动加圆角矩形 grouped background
        //   跟 selectionSection / share+heart+import 段 1:1
        // V6.282: preview 段 .primaryAction → .automatic + .toolbarSoloCluster()
        ToolbarItem(placement: .automatic) {
            // V6.96.8 (P0-1): 预览 icon "eye" → "eye.fill"
            //   macOS QuickLook 真版用 eye.fill (fill = "已查看" 状态)
            //   outline 是 "未查看" — 用在 QuickLook 上下文语义错位
            // V6.96.14: 预览 button 改 selectionEmpty 时也 disabled (跟导出/删除同步)
            //   之前只 .disabled(!selectionSingle) — 0 选时 selectionSingle 是 false, 实际已经 disabled
            //   显式 .disabled(selectionEmpty || !selectionSingle) 让 disabled 条件一目了然
            Button { toolbarActions.onQuickLook() } label: {
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                Label(Copy.toolbarPreviewLabel, systemImage: IconNames.eyeFill)
            }
            .toolbarSymbolButton()
            .toolbarSoloCluster()
            .disabled(selectionEmpty || !selectionSingle)
            .help(selectionEmpty ? "请先选中照片" : !selectionSingle ? "只能预览单张照片" : "快速查看 (空格)")
            .accessibilityLabel(Copy.a11yToolbarPreview)
        }
    }
}
