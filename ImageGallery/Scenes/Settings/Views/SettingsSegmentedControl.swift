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
    @State private var showsFocusRing = false
    @State private var suppressFocusRing = false
    @ScaledMetric(relativeTo: .body) private var labelSize: CGFloat = 12
    @ScaledMetric(relativeTo: .body) private var scaleUnit: CGFloat = 1

    private var controlHeight: CGFloat { max(28, 28 * scaleUnit) }
    private let controlRadius: CGFloat = 7
    private let segmentRadius: CGFloat = 5

    var body: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(options, id: \.self) { option in
                segment(for: option)
            }
        }
        .padding(Spacing.xxs)
        .frame(width: totalWidth * max(1, scaleUnit), height: controlHeight)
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
        // Pointer clicks focus this group too, but only keyboard focus should
        // paint the accent ring. A zero-distance drag marks a pointer press
        // before the button action runs and suppresses the ring until the
        // next keyboard selection.
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    suppressFocusRing = true
                    showsFocusRing = false
                }
        )
        .onChange(of: isFocused) { _, focused in
            if focused {
                showsFocusRing = !suppressFocusRing
            } else {
                showsFocusRing = false
                suppressFocusRing = false
            }
        }
        .onKeyPress(.leftArrow) { noteKeyboardSelection(); moveSelection(by: -1); return .handled }
        .onKeyPress(.rightArrow) { noteKeyboardSelection(); moveSelection(by: 1); return .handled }
        .overlay {
            if showsFocusRing {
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
                .font(Typography.settingsSegment(size: labelSize, selected: isSelected))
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
        .help(label(option))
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

    private func noteKeyboardSelection() {
        suppressFocusRing = false
        showsFocusRing = true
    }

    private func moveSelection(by delta: Int) {
        guard !options.isEmpty,
              let current = options.firstIndex(of: selection) else { return }
        let next = (current + delta + options.count) % options.count
        selection = options[next]
    }
}
