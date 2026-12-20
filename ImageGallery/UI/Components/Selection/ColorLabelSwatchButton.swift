//
//  ColorLabelSwatchButton.swift
//  ImageGallery
//
//  One color-label swatch with the shared selected treatment. The filter
//  inspector uses it for multi-select color filtering; the detail inspector
//  uses the same control for the photo's single color label.
//

import SwiftUI

struct ColorLabelSwatchButton: View {
    let label: PhotoColorLabelPresentation.Label
    let isSelected: Bool
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(nsImage: PhotoColorLabelPresentation.swatch(
                for: label.value,
                dimension: 14,
                border: label.value == nil ? InkPalette.secondaryNSColor : .separatorColor,
                borderWidth: label.value == nil ? 1.5 : 1,
                showsEmptyFill: false
            ))
            .overlay {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(Typography.colorSwatchCheckmarkIcon)
                        .foregroundStyle(Surface.textPrimary)
                        .frame(width: 12, height: 12)
                        .background(Surface.contentCanvas, in: Circle())
                        .offset(x: 5, y: 5)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: LayoutMetrics.compactControlHeight, height: PhotosChromeRhythm.panelActionHeight)
            .choiceSurface(RoundedRectangle(cornerRadius: Radius.xs, style: .continuous), selected: isSelected)
            .contentShape(Rectangle())
        }
        .buttonStyle(InspectorButtonStyle(
            shape: RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
        ))
        .help(label.name)
        .accessibilityLabel(label.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}
