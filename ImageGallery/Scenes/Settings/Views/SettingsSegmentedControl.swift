//
//  SettingsSegmentedControl.swift
//  ImageGallery
//
//  Neutral, equal-width segmented control for Settings. The system segmented
//  style always paints its selected segment with the accent color; Settings
//  uses the shared compact choice so the sidebar remains the only solid brand block.
//

import SwiftUI

struct SettingsSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    let accessibilityLabel: String
    let accessibilityIdentifier: String
    var totalWidth: CGFloat = 252

    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.controlActiveState) private var windowState
    @State private var hovered: Option?
    @FocusState private var isFocused: Bool
    @State private var showsFocusRing = false
    @State private var suppressFocusRing = false
    @ScaledMetric(relativeTo: .body) private var labelSize: CGFloat = 12
    @ScaledMetric(relativeTo: .body) private var scaleUnit: CGFloat = 1

    private var controlHeight: CGFloat { LayoutMetrics.controlHeight * max(1, scaleUnit) }
    private let controlRadius = Radius.md

    var body: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(options, id: \.self) { option in
                segment(for: option)
            }
        }
        .padding(Spacing.xxs)
        .frame(width: totalWidth * max(1, scaleUnit), height: controlHeight)
        .background {
            RoundedRectangle(cornerRadius: controlRadius, style: .continuous)
                .fill(Surface.textPrimary.opacity(0.035))
        }
        .overlay {
            let strong = contrast == .increased || increaseContrastOverride
            RoundedRectangle(cornerRadius: controlRadius, style: .continuous)
                .strokeBorder(strong ? Surface.textSecondary : Surface.textPrimary.opacity(0.14), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        // One tab stop for the whole control, matching NSSegmentedControl.
        // Left/right arrows change the selection while the group has focus.
        .focusable(enabled)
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
        .onKeyPress(.leftArrow) { moveSelection(by: -1) }
        .onKeyPress(.rightArrow) { moveSelection(by: 1) }
        .onChange(of: windowState) { _, state in
            if state != .key { hovered = nil }
        }
        .onChange(of: enabled) { _, active in
            if !active {
                isFocused = false
                showsFocusRing = false
                suppressFocusRing = false
                hovered = nil
            }
        }
        .overlay {
            if enabled && windowState == .key && isFocused && showsFocusRing {
                RoundedRectangle(cornerRadius: controlRadius, style: .continuous)
                    .strokeBorder(InkPalette.link, lineWidth: 2)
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
            isFocused = true
            selection = option
        } label: {
            Text(label(option))
                .font(Typography.settingsSegment(size: labelSize, selected: isSelected))
                .foregroundStyle(isSelected ? Surface.textPrimary : Surface.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .choiceSurface(
                    RoundedRectangle(cornerRadius: Radius.sm, style: .continuous),
                    selected: isSelected,
                    idleFill: enabled && hovered == option ? Surface.hover : .clear
                )
                .contentShape(Rectangle())
        }
        // Plain buttons already dim their labels and selection marks when disabled.
        .buttonStyle(.plain)
        .onHover { inside in
            if inside && enabled && windowState == .key { hovered = option }
            else if hovered == option { hovered = nil }
        }
        .controlMotion(hovered: hovered == option)
        .help(label(option))
        .focusable(false)
        .accessibilityLabel(label(option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func moveSelection(by delta: Int) -> KeyPress.Result {
        guard enabled, let current = options.firstIndex(of: selection) else { return .ignored }
        suppressFocusRing = false
        showsFocusRing = true
        selection = options[(current + delta + options.count) % options.count]
        return .handled
    }
}
