//
//  PhotoToolbarDelete.swift
//  ImageGallery
//
//  V6.267 (P1 toolbar 视觉分组续): delete 段独立 func — toolbarContent 装配层拆段
//    V6.266 selection 段 (export+delete) 1 cluster 2 button 圆角矩形
//    V6.267: 拆 selection 段 (export) 1 button 圆角矩形 + delete 1 button 独立圆角矩形
//    满足用户 "导入、删除一组" 需求 (delete 跟 import 业务相邻, 视觉分组独立)
//    范式: 跟 V6.264 previewSection 抽走范式一致 (selection 段 func 内部 0 拆段, 装配层拆)
//    0 业务代码改动
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func deleteSection() -> some ToolbarContent {
        // V6.267: delete 段独立 .primaryAction placement — SwiftUI 系统自动加圆角矩形 grouped background
        //   跟 selection/preview/zoom/filter/more/import 段 1:1
        // V6.282: delete 段 .primaryAction → .automatic + .toolbarSoloCluster()
        ToolbarItem(placement: .automatic) {
            // V6.96.34: delete button 改 Button(role: .destructive) — 走 native destructive role 路径
            //   ToolbarButtonStyle.makeBody 内部读 Configuration.role, role == .destructive 时 idle 走 .red
            //   视觉锤: trash.fill (实心) + destructive role 双重, 跟 import cancel button (也 .destructive) 范式统一
            // V6.262.3: trash 改 trash.fill — Photos 真版 selection 段 delete button 用 trash.fill
            Button(role: .destructive) { toolbarActions.onDelete() } label: {
                Label(Copy.toolbarDeleteLabel, systemImage: "trash.fill")
            }
            .toolbarSymbolButton()
            .toolbarSoloCluster()
            .disabled(selectionEmpty)
            .help(selectionEmpty ? "请先选中照片" : "删除选中照片")
            .accessibilityLabel(Copy.a11yToolbarDelete)
        }
    }
}
