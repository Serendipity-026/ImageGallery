//
//  PhotoInfoInspectorMenuViews.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - Viewer-owned trailing inspector stays inside the main window
//   - section header: secondary, semibold caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: Viewer-owned floating-presentation state
//   - I 键 toggle
//
//  分组字段:
//   - 可编辑信息: note
//   - 基础信息: filename / capture date / dimensions / fileSize
//   - 文件位置: fileURL.path / parent folder name (如果有)
//   - 整理: tags / albums / rating are directly actionable
//

import AppKit
import SwiftUI

/// A nil value represents a mixed selection; clicking any position applies it
/// to the whole selection. A shared current rating toggles off when clicked.
struct InspectorRatingControl: View {
    let rating: Int?
    let identifier: String
    let onSet: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { star in
                let filled = star <= (rating ?? 0)
                let clears = rating == star
                Button {
                    onSet(clears ? 0 : star)
                } label: {
                    Image(systemName: filled ? "star.fill" : "circle.fill")
                        .font(filled ? Typography.tableRatingFilledIcon : Typography.tableRatingEmptyIcon)
                        .foregroundStyle(filled ? Surface.textPrimary : Surface.textSecondary)
                        .frame(width: 22, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.xs)))
                .help(clears ? String(localized: "photoRatingClearHint", defaultValue: "清除评级") : Copy.ratingStars(star))
                .accessibilityLabel(clears ? String(localized: "photoRatingClearHint", defaultValue: "清除评级") : Copy.ratingStars(star))
                .accessibilityIdentifier("\(identifier)-\(star)")
            }
            if rating == nil {
                Text(Copy.batchInfoMixedValue)
                    .font(Typography.panelFieldLabel)
                    .foregroundStyle(Surface.textSecondary)
                    .padding(.leading, Spacing.xs)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.inspectorLabelRating)
        .accessibilityValue(rating.map { $0 == 0 ? Copy.detailNoRating : Copy.ratingStars($0) } ?? Copy.batchInfoMixedValue)
        .accessibilityIdentifier(identifier)
        .transaction { $0.animation = nil }
    }
}

struct InspectorColorLabelMenu: View {
    let selection: PhotoSelectionColorLabel
    let identifier: String
    let onSet: (String?) -> Void

    var body: some View {
        Menu {
            PhotoColorLabelMenuOptions(selection: selection, onSet: onSet)
        } label: {
            if case let .shared(value) = selection {
                Label {
                    Text(summary)
                } icon: {
                    Image(nsImage: PhotoColorLabelPresentation.swatch(for: value))
                        .renderingMode(.original)
                }
                .font(Typography.panelFieldValue)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(summary)
                    .font(Typography.panelFieldValue)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel(String(localized: "colorLabel", defaultValue: "色标"))
        .accessibilityValue(summary)
        .accessibilityIdentifier(identifier)
    }

    private var summary: String {
        switch selection {
        case .mixed: Copy.batchInfoMixedValue
        case let .shared(value): PhotoColorLabelPresentation.name(for: value)
        }
    }

}

struct PhotoColorLabelMenuOptions: View {
    let selection: PhotoSelectionColorLabel
    let onSet: (String?) -> Void

    var body: some View {
        ForEach(PhotoColorLabelPresentation.labels) { label in
            option(label.value)
        }
    }

    private func option(_ value: String?) -> some View {
        Toggle(isOn: Binding(
            get: { selection == .shared(value) },
            set: { _ in onSet(selection.selecting(value)) }
        )) {
            Label {
                Text(PhotoColorLabelPresentation.name(for: value))
            } icon: {
                Image(nsImage: PhotoColorLabelPresentation.swatch(for: value))
                    .renderingMode(.original)
            }
        }
    }
}
