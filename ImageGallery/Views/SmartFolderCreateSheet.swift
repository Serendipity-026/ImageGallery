//
//  SmartFolderCreateSheet.swift
//  ImageGallery
//
//  P4.1.1 智能文件夹创建 sheet — Photos.app "Save as Smart Album" 范式
//
//  UX:
//  - Title: "新建智能文件夹"
//  - Name TextField (placeholder + 32pt SF Symbol icon preview)
//  - 图标 LazyVGrid 5 列 × 13 SF Symbol (single-select 高亮)
//  - 筛选条件 preview (来自 sheet 打开时快照的 model.filterState)
//  - Save / Cancel
//
//  V1 简化: 不在 sheet 内独立编辑 filter (edit UI 留 V4.x)
//    拿当前 model.filterState 作 snapshot, sheet 打开后改 toolbar filter 不影响
//
//

import SwiftUI

struct SmartFolderCreateSheet: View {
    let initialFilter: FilterState
    /// closure: caller 负责 create + dismiss
    let onSave: (String, String, FilterState) -> Void  // name, iconName (raw SF Symbol), filterState

    @Environment(\.dismiss) private var dismiss
    // V6.95.3 (visual V-1.1): colorScheme 注入 — icon preview/cell 走 Surface.selected(for:)/selectedStrong(for:)
    //   V6.95.3 commit message 提了 5 个 view 加 @Environment(\.colorScheme) 包括 SmartFolderCreateSheet, 但实际漏了
    //   V6.95.5.4 hotfix 补
    @Environment(\.colorScheme) private var colorScheme
    @State private var name: String = ""
    @State private var selectedIcon: SmartFolderIcon = .star

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Spacing.md),
        count: 5
    )

    // MARK: - 派生

    private var trimmed: String {
        name.trimmingCharacters(in: .whitespaces)
    }

    private var isValid: Bool {
        !trimmed.isEmpty
    }

    /// 4 维 filter 摘要 — 跟 P4.2 live preview 同风格
    private var filterSummaryParts: [String] {
        let f = initialFilter
        // V6.37.4: 走 Copy — printf %lld 而非 Swift 字符串插值, zh-Hant 可重排语序
        return [
            f.folders.isEmpty ? nil : Copy.smartFolderFolderCount(f.folders.count),
            f.tags.isEmpty ? nil : Copy.smartFolderTagCount(f.tags.count),
            f.shapes.isEmpty ? nil : Copy.smartFolderShapeCount(f.shapes.count),
            f.minRating > 0 ? Copy.smartFolderMinRating(f.minRating) : nil
        ].compactMap { $0 }
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            // Header: icon 预览 + Name
            HStack(spacing: Spacing.md) {
                Image(systemName: selectedIcon.rawValue)
                    .font(Typography.sectionIcon)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous)
                            .fill(Surface.selected(for: colorScheme))
                    )
                TextField(Copy.smartFolderNamePlaceholder, text: $name)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { saveIfValid() }
            }

            // 图标选择
            VStack(alignment: .leading, spacing: Spacing.xsPlus) {
                Text(Copy.smartFolderIconSection)
                    .font(Typography.subheadline)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: columns, spacing: Spacing.md) {
                    ForEach(SmartFolderIcon.allCases) { icon in
                        IconCell(icon: icon, isSelected: icon == selectedIcon)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedIcon = icon
                            }
                    }
                }
            }

            Divider()

            // 筛选条件 preview
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(Copy.smartFolderFilterSection)
                    .font(Typography.subheadline)
                    .foregroundStyle(.secondary)
                if initialFilter.isActive {
                    Text(filterSummaryParts.joined(separator: " · "))
                        .font(Typography.callout)
                } else {
                    Text(Copy.smartFolderEmptyFilterHint)
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // 操作栏
            HStack {
                Button(Copy.cancel, role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(Copy.create) { saveIfValid() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid)
            }
        }
        .padding(Spacing.xl)
        .frame(width: 480, height: 420)
        .accessibilityLabel("创建智能文件夹")
    }

    private func saveIfValid() {
        guard isValid else { return }
        onSave(trimmed, selectedIcon.rawValue, initialFilter)
        dismiss()
    }
}

// MARK: - Icon cell (private subview)

private struct IconCell: View {
    let icon: SmartFolderIcon
    let isSelected: Bool
    // V6.95.5.4: IconCell 嵌套 view 也需要 @Environment(\.colorScheme) 注入
    //   之前只给 SmartFolderCreateSheet 加了, IconCell 用 Surface.selectedStrong(for: colorScheme) 编译失败
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(systemName: icon.rawValue)
            .font(Typography.formTitle)
            .frame(width: 40, height: 36)
            .background(
                RoundedRectangle(cornerRadius: Radius.popover, style: .continuous)
                    .fill(isSelected ? Surface.selectedStrong(for: colorScheme) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.popover, style: .continuous)
                    .stroke(
                        isSelected ? Color.accentColor : Color.secondary.opacity(0.3),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .help(icon.displayName)
            .accessibilityLabel(icon.displayName)
    }
}
