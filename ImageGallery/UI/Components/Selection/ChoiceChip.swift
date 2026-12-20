//
//  ChoiceChip.swift
//  ImageGallery
//
//  Shared selectable capsule used by the filter inspector and the detail
//  inspector. Selection reads through fill plus a one-point accent border so
//  the two panels present the same choice language.
//

import SwiftUI

struct ChoiceChip: View {
    let title: String
    let isSelected: Bool
    let identifier: String
    var fillsColumn: Bool = false
    var wrapsText: Bool = false
    var isTag = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xxs) {
                if isTag {
                    Image(systemName: isSelected ? "checkmark" : "number")
                        .font(Typography.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? Surface.activeControl : Surface.textSecondary)
                        .frame(width: 12)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(Typography.panelFieldValue)
                    .foregroundStyle(Surface.textPrimary)
                    .lineLimit(wrapsText ? nil : 1)
                    .fixedSize(horizontal: false, vertical: wrapsText)
                    .multilineTextAlignment(.leading)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            .frame(maxWidth: fillsColumn ? .infinity : nil, minHeight: PhotosChromeRhythm.panelActionHeight)
            .choiceSurface(Capsule(), selected: isSelected, idleFill: Surface.hover)
            .contentShape(Capsule())
        }
        .buttonStyle(InspectorButtonStyle(shape: Capsule()))
        .help(isTag ? "#" + title : title)
        .accessibilityLabel(isTag ? "#" + title : title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Shared disclosure for long tag lists in both inspectors. Keep the text
/// quiet while giving it the same minimum desktop hit height as nearby controls.
struct InspectorTagExpansionButton: View {
    let isExpanded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(isExpanded
                 ? String(localized: "filterShowLess", defaultValue: "收起")
                 : String(localized: "filterShowAll", defaultValue: "显示全部"))
                .font(Typography.panelAction)
                .foregroundStyle(Surface.textSecondary)
                .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.xs)))
        .accessibilityIdentifier("inspectorTagExpansion")
    }
}

/// A compact selection stays distinct from a solid navigation selection.
/// Keep the mark inside the shape so focus and hit geometry remain independent.
private struct ChoiceSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let selected: Bool
    let idleFill: Color
    let idleEdge: Color
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background(shape.fill(selected ? Surface.selectedStrong(for: scheme) : idleFill))
            .overlay {
                shape.strokeBorder(
                    selected ? Surface.activeControl : idleEdge,
                    lineWidth: selected && (contrast == .increased || increaseContrastOverride) ? 2 : 1
                )
                .allowsHitTesting(false)
            }
            .animation(Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion), value: selected)
    }
}

extension View {
    func choiceSurface<S: InsettableShape>(
        _ shape: S, selected: Bool, idleFill: Color = .clear, idleEdge: Color = .clear
    ) -> some View {
        modifier(ChoiceSurface(shape: shape, selected: selected, idleFill: idleFill, idleEdge: idleEdge))
    }
}
