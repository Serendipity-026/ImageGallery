//
//  SettingsSegmentedControl.swift
//  ImageGallery
//
//  Neutral, equal-width segmented control for Settings. The system segmented
//  style always paints its selected segment with the accent color; Settings
//  needs a quiet raised face so the sidebar remains the only solid brand block.
//

import SwiftUI

struct SettingsSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    let accessibilityLabel: String
    let accessibilityIdentifier: String
    var totalWidth: CGFloat = 252

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isFocused: Bool

    private let controlHeight: CGFloat = 28
    private let controlRadius: CGFloat = 7
    private let segmentRadius: CGFloat = 5

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                segment(for: option)
            }
        }
        .padding(2)
        .frame(width: totalWidth, height: controlHeight)
        .background {
            RoundedRectangle(cornerRadius: controlRadius)
                .fill(Surface.textPrimary.opacity(0.035))
        }
        .overlay {
            RoundedRectangle(cornerRadius: controlRadius)
                .strokeBorder(Surface.textPrimary.opacity(0.14), lineWidth: 1)
        }
        .contentShape(Rectangle())
        // One tab stop for the whole control, matching NSSegmentedControl.
        // Left/right arrows change the selection while the group has focus.
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { moveSelection(by: -1); return .handled }
        .onKeyPress(.rightArrow) { moveSelection(by: 1); return .handled }
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: controlRadius + 2)
                    .stroke(InkPalette.link, lineWidth: 2)
                    .padding(-4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(label(selection))
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    private func segment(for option: Option) -> some View {
        let isSelected = option == selection

        return Button {
            selection = option
        } label: {
            Text(label(option))
                .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Surface.textPrimary : Surface.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: segmentRadius)
                            .fill(selectedFace)
                            .overlay {
                                RoundedRectangle(cornerRadius: segmentRadius)
                                    .strokeBorder(selectedEdge, lineWidth: 1)
                            }
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(label(option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var selectedFace: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.12)
            : Color(nsColor: .controlBackgroundColor)
    }

    private var selectedEdge: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.10)
            : Color.black.opacity(0.08)
    }

    private func moveSelection(by delta: Int) {
        guard !options.isEmpty,
              let current = options.firstIndex(of: selection) else { return }
        let next = (current + delta + options.count) % options.count
        selection = options[next]
    }
}
