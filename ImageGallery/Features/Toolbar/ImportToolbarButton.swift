//
//  ImportToolbarButton.swift
//  ImageGallery
//
//  V6.283: 删 importSection (用户要求移除 import button, 走 ⌘O / drag-drop / File 菜单)
//   保留 progressSection (导入进度条, 跟 import 分离, 独立段)
//   替代入口 (用户仍可导入图片):
//     - ⌘O 快捷键 (AppleScript "open" cmd / File 菜单 Open)
//     - 拖入图片到 grid (drag-drop)
//     - File 菜单 "Import..." (NSOpenPanel)
//     - 空 grid 状态 "导入图片" CTA 按钮
//
//  关联字段:
//   - importProgress (ContentViewModel.importVM.importProgress) — 0~1
//   - 调用方: PhotoToolbarView.swift (toolbarContent 装配) — progressSection() 单次调用
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func progressSection() -> some ToolbarContent {
        if importProgress > 0 {
            ToolbarItemGroup(placement: .secondaryAction) {
                HStack(spacing: Spacing.xs) {
                    ProgressView(value: importProgress)
                        .progressViewStyle(.linear)
                        .frame(width: 80)
                    // V6.95.4: 进度文字 12pt captionPlus + 等宽数字
                    Text("\(Int(importProgress * 100))%")
                        .font(Typography.captionPlus.monospacedDigit())
                        .foregroundStyle(Surface.textSecondary)
                }
                .help("导入进度 \(Int(importProgress * 100))%")
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Copy.a11yToolbarImportProgress)
                .accessibilityValue("\(Int(importProgress * 100))%")
            }
        }
    }
}
