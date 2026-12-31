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
        .inspectorMenuControl()
        .accessibilityLabel(String(localized: "colorLabel", defaultValue: "色标"))
        .accessibilityValue(summary)
        .accessibilityIdentifier(identifier)
    }

    private var summary: String {
        switch selection {
        case .mixed: Copy.Library.batchInfoMixedValue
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

struct PhotoRatingMenuOptions: View {
    let current: Int?
    var usesShortcuts = false
    let onSet: (Int) -> Void

    var body: some View {
        ForEach(RatingShortcuts.routes, id: \.rating) { route in
            let rating = route.rating
            if rating == 0 { Divider() }
            Button {
                onSet(rating)
            } label: {
                if rating == 0 {
                    Text(Copy.Accessibility.toolbarRatingClear)
                } else if current == rating {
                    Label(Copy.Navigation.ratingStars(rating), systemImage: "checkmark")
                } else {
                    Text(Copy.Navigation.ratingStars(rating))
                }
            }
            .disabled(rating == 0 && current == 0)
            .keyboardShortcut(usesShortcuts ? KeyboardShortcut(route.key, modifiers: route.modifiers) : nil)
        }
    }
}
