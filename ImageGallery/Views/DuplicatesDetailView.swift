//
//  DuplicatesDetailView.swift
//  ImageGallery
//
//  V3.6.15 NEW: 重复图详情面板（仿 TrashDetailView 的"操作中心"模式）。
//  在 sidebar 切到「重复图」时显示：
//  - 状态区：找到 N 组重复，M 张可清理
//  - 操作区："保留每组最新" 按钮
//  - 危险操作：暂留空（重复图本身不危险）
//

import SwiftUI

struct DuplicatesDetailView: View {
    let duplicateGroupCount: Int
    let purgeableCount: Int
    let purgeableSize: Int64
    // V6.09: 透传 model.settings.trashRetentionDays——之前 hardcode `TrashRetentionDays.defaultValue.rawValue`
    //   跟用户在 Settings 设的天数脱节（V6.08 #5 在 PhotoGridEmptyState 修过同类问题）
    let retentionDays: Int
    let onKeepNewestPerGroup: () -> Void

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // ─── 状态区 ───
            VStack(spacing: Spacing.xs) {
                Image(systemName: IconNames.docOnDoc)
                    .font(Typography.title)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.orange)
                Text(Copy.duplicatesFoundGroups(duplicateGroupCount))
                    .font(Typography.title2)
                    .foregroundStyle(Surface.textPrimary)
                if purgeableCount > 0 {
                    Text(Copy.duplicatesCleanable(purgeableCount, size: formattedSize))
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                } else {
                    Text(Copy.duplicatesNone)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                }
            }
            .padding(.top, Spacing.lg)

            Divider()

            // ─── 操作区 ───
            VStack(spacing: Spacing.sm) {
                // V6.95.19 (V-6 P0 T2): "保留每组最新" 按钮加 destructive 视觉锤
                //   操作实质删除 N-1 张不可逆 (虽然走 undo 但 Photos 真版用红色暗示)
                //   之前 .borderedProminent + 蓝色 tint 跟 "永久删除" 视觉重量一样, 误导
                //   改 .bordered + Palette.destructive tint — 跟 TrashDetailView 永久删除同款
                //   pressable 保留 (V2 P1-1 范式, 跟 MultiSelectDetailView 评分按钮一致)
                //   .controlSize(.large) 保留 (跟 MultiSelectDetailView 5 action 统一)
                Button {
                    onKeepNewestPerGroup()
                } label: {
                    Label(Copy.keepNewestPerGroup, systemImage: IconNames.checkmarkCircle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .buttonStyle(.pressable)
                .tint(Palette.destructive)
                .disabled(purgeableCount == 0)

                Text(Copy.duplicatesExplanation(retentionDays: retentionDays))
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textTertiary)
                    .multilineTextAlignment(.center)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Spacing.lg)
    }

    private var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: purgeableSize, countStyle: .file)
    }
}

#Preview {
    DuplicatesDetailView(
        duplicateGroupCount: 3,
        purgeableCount: 7,
        purgeableSize: 25_165_824,
        retentionDays: 30,
        onKeepNewestPerGroup: {}
    )
    .frame(width: SheetMetrics.tallWidth, height: SheetMetrics.tallHeight)
}
