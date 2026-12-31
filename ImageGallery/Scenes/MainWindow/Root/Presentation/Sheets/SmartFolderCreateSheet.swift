//
//  SmartFolderCreateSheet.swift
//  ImageGallery
//
//  Smart folder creation sheet for the main window.
//
//  UX:
//  - Title: "新建智能文件夹"
//  - Name TextField (placeholder + 32pt SF Symbol icon preview)
//  - Icon LazyVGrid with single-select highlighting
//  - Filter preview from the filter state captured when the sheet opens
//  - Save / Cancel
//
//

import SwiftUI

struct SmartFolderCreateSheet: View {
    let initialFilter: FilterState
    /// Saves name, raw SF Symbol icon name, and captured filter state.
    /// A false result keeps the form open so its input can be retried.
    let onSave: (String, String, FilterState) -> Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var name: String = ""
    @State private var selectedIcon: SmartFolderIcon = .star

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: Spacing.md),
        count: 5
    )

    // MARK: - Derived state

    private var trimmed: String {
        name.trimmingCharacters(in: .whitespaces)
    }

    private var isValid: Bool {
        !trimmed.isEmpty
    }

    /// Human-readable summary of the captured filter dimensions.
    private var filterSummaryParts: [String] {
        let f = initialFilter
        var parts: [String] = []
        if !f.folders.isEmpty { parts.append(Copy.Navigation.smartFolderFolderCount(f.folders.count)) }
        if !f.tags.isEmpty { parts.append(Copy.Navigation.smartFolderTagCount(f.tags.count)) }
        if f.tags.count > 1 && f.tagMatchMode == .all { parts.append(String(localized: "filterTagModeAll", defaultValue: "标签：全部匹配")) }
        if f.minRating > 0 { parts.append(Copy.Navigation.smartFolderMinRating(f.minRating)) }
        if f.unratedOnly { parts.append(String(localized: "filterUnrated", defaultValue: "未评分")) }
        if !f.mediaKinds.isEmpty { parts.append(LibraryMediaKind.allCases.filter { f.mediaKinds.contains($0) }.map(\.sidebarTitle).joined(separator: "、")) }
        if !f.colorLabels.isEmpty { parts.append(PhotoColorLabelPresentation.labels.filter { f.colorLabels.contains($0.value ?? "none") }.map(\.name).joined(separator: "、")) }
        if let size = f.sizeRange { parts.append(size.title) }
        if !f.documentFormats.isEmpty { parts.append(DocumentFormat.allCases.filter { f.documentFormats.contains($0) }.map(\.title).joined(separator: "、")) }
        if let date = f.importDateDescription { parts.append(String(localized: "filterImportDate", defaultValue: "导入日期") + "：" + date) }
        return parts
    }

    // MARK: - Body

    var body: some View {
        AppFormDialog(title: Copy.Navigation.smartFolderSheetTitle, width: 480, height: 400) {
            HStack(spacing: Spacing.md) {
                Image(systemName: selectedIcon.rawValue)
                    .font(Typography.sectionIcon)
                    .foregroundStyle(Surface.activeControl)
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous)
                            .fill(Surface.selected(for: colorScheme))
                    )
                TextField(formPrompt: Copy.Navigation.smartFolderNamePlaceholder, text: $name)
                    .formField()
                    .accessibilityIdentifier("smartFolderName")
                    .onSubmit { saveIfValid() }
            }

            VStack(alignment: .leading, spacing: Spacing.xsPlus) {
                Text(Copy.Navigation.smartFolderIconSection)
                    .font(Typography.subheadline)
                    .foregroundStyle(Surface.textSecondary)
                LazyVGrid(columns: columns, spacing: Spacing.md) {
                    ForEach(SmartFolderIcon.allCases) { icon in
                        IconCell(
                            icon: icon,
                            isSelected: icon == selectedIcon,
                            action: { selectedIcon = icon }
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(Copy.Navigation.smartFolderFilterSection)
                    .font(Typography.subheadline)
                    .foregroundStyle(Surface.textSecondary)
                if initialFilter.isActive {
                    Text(filterSummaryParts.joined(separator: " · "))
                        .font(Typography.callout)
                } else {
                    Text(Copy.Navigation.smartFolderEmptyFilterHint)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                }
            }
            .sectionDivider(visible: true, stackSpacing: Spacing.lg, gap: Spacing.xxl)
        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Navigation.create) { saveIfValid() }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
                .disabled(!isValid)
                .accessibilityIdentifier("smartFolderCreate")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Accessibility.a11yCreateSmartFolder)
    }

    private func saveIfValid() {
        guard isValid else { return }
        if onSave(trimmed, selectedIcon.rawValue, initialFilter) {
            dismiss()
        }
    }
}

// MARK: - Icon cell (private subview)

private struct IconCell: View {
    let icon: SmartFolderIcon
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon.rawValue)
                .font(Typography.formTitle)
                .frame(width: 40, height: 36)
                .choiceSurface(
                    RoundedRectangle(cornerRadius: Radius.md, style: .continuous),
                    selected: isSelected,
                    idleEdge: Surface.textSecondary.opacity(0.3)
                )
        }
        // Retain the compact custom option shape while delegating focus,
        // hover, keyboard activation, and VoiceOver button semantics to
        // the native control.
        .buttonStyle(.plain)
        .help(icon.displayName)
        .accessibilityLabel(icon.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
