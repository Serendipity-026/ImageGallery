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
                border: label.value == nil ? .secondaryLabelColor : .separatorColor,
                showsEmptyFill: false
            ))
            .overlay {
                if label.value == nil {
                    Rectangle()
                        .strokeBorder(Surface.textSecondary, lineWidth: 1)
                        .frame(width: 14, height: 14)
                }
            }
            .frame(width: 20, height: PhotosChromeRhythm.panelActionHeight)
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
