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
        return [
            f.folders.isEmpty ? nil : Copy.smartFolderFolderCount(f.folders.count),
            f.tags.isEmpty ? nil : Copy.smartFolderTagCount(f.tags.count),
            f.shapes.isEmpty ? nil : Copy.smartFolderShapeCount(f.shapes.count),
            f.minRating > 0 ? Copy.smartFolderMinRating(f.minRating) : nil
        ].compactMap { $0 }
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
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

            VStack(alignment: .leading, spacing: Spacing.xsPlus) {
                Text(Copy.smartFolderIconSection)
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

            Divider()

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(Copy.smartFolderFilterSection)
                    .font(Typography.subheadline)
                    .foregroundStyle(Surface.textSecondary)
                if initialFilter.isActive {
                    Text(filterSummaryParts.joined(separator: " · "))
                        .font(Typography.callout)
                } else {
                    Text(Copy.smartFolderEmptyFilterHint)
                        .font(Typography.caption)
                        .foregroundStyle(Surface.textSecondary)
                }
            }

                }
                .padding(Spacing.xl)
            }
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)

            Divider()

            HStack {
                Button(Copy.cancel, role: .cancel) { dismiss() }
                    .sheetSecondaryActionStyle()
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(Copy.create) { saveIfValid() }
                    .sheetPrimaryActionStyle()
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid)
            }
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.md)
        }
        .frame(width: 480, height: 420)
        .accessibilityLabel(Copy.a11yCreateSmartFolder)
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

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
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
                            isSelected ? Color.accentColor : Surface.textSecondary.opacity(0.3),
                            lineWidth: isSelected ? 1.5 : 1
                        )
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
