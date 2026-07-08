//
//  MainSplitView+ViewHelpers.swift
//  ImageGallery
//
//  MainSplitView view helpers (dropOverlay — Finder 拖入时的 dashed accent overlay)
//  V6.96.42 (UI refactor): 从 MainSplitView.swift 抽出 — 1 抽 28 行 (1-indexed 435-462)
//
//  抽走段:
//   - dropOverlay (V6.95.50 引入: .dropDestination(for: URL.self) isTargeted=true 触发)
//
//  范式: 跟 V6.96.40 抽 DetailRatingPickerRow 范式一致
//   - private var → var (跨 extension file internal)
//   - 0 业务逻辑改动 (body .overlay { isDropTargeted ? dropOverlay : ... } 0 改)
//
//  V6.95.50: dropOverlay dashed accent border (4pt line, [8, 4] dash pattern) + .fill(Material.dropOverlay) 0.95 opacity
//   跟 Photos 真版拖入视觉锤对齐 (dashed accent + 半透 material 罩层)
//  V6.95.32: radius .floating 走 token (跟 toolbar 浮岛圆角一致)
//  V6.95.16: Copy.dropReleaseToImport / Copy.dropSupportedTypes 走 i18n 字典 (R-13 a11y P2)
//

import SwiftUI

extension MainSplitView {
    // MARK: - Drop Overlay

    var dropOverlay: some View {
        ZStack {
            Rectangle()
                .fill(Material.dropOverlay)
                .opacity(0.95)
            RoundedRectangle(cornerRadius: Radius.floating)
                .strokeBorder(
                    Color.accentColor,
                    style: StrokeStyle(lineWidth: BorderWidth.focus, dash: [8, 4])
                )
                .padding(Spacing.sm)
            VStack(spacing: Spacing.md) {
                Image(systemName: IconNames.squareAndArrowDownFill)
                    .font(Typography.emptyStateIconLarge)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
                Text(Copy.dropReleaseToImport)
                    .font(Typography.title.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(Copy.dropSupportedTypes)
                    .font(Typography.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .allowsHitTesting(false)
    }
}
