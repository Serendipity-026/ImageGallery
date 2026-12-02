//
//  ChromeSlider.swift
//  ImageGallery
//
//  Thin track slider that keeps the native slider's accessibility contract
//  (AXSlider, value, adjustable actions) while drawing the product ink colors.
//

import Foundation
import SwiftUI

struct ChromeSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let width: CGFloat
    let accessibilityLabel: String
    let accessibilityValue: String
    let accessibilityIdentifier: String
    let help: String?
    /// Whether this slider draws its own focus ring. The viewer disables it
    /// because its ring wraps the whole zoom cluster instead.
    let drawsFocusRing: Bool
    /// Optional external focus-visibility mirror for a surrounding control
    /// group. It follows keyboard focus, never a mouse drag.
    let keyboardFocus: Binding<Bool>?
    let onValueChanged: (Double) -> Void

    @State private var isDragging = false
    @State private var keyboardFocusVisible = false
    @State private var lastPointerInteraction = Date.distantPast
    @FocusState private var isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled

    private let thumbDiameter: CGFloat = 12
    private let trackHeight: CGFloat = 3

    init(
        value: Double,
        range: ClosedRange<Double>,
        step: Double = 1,
        width: CGFloat = 80,
        accessibilityLabel: String,
        accessibilityValue: String,
        accessibilityIdentifier: String,
        help: String? = nil,
        drawsFocusRing: Bool = true,
        keyboardFocus: Binding<Bool>? = nil,
        onValueChanged: @escaping (Double) -> Void
    ) {
        self.value = value
        self.range = range
        self.step = step
        self.width = width
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityValue = accessibilityValue
        self.accessibilityIdentifier = accessibilityIdentifier
        self.help = help
        self.drawsFocusRing = drawsFocusRing
        self.keyboardFocus = keyboardFocus
        self.onValueChanged = onValueChanged
    }

    var body: some View {
        GeometryReader { proxy in
            let usable = max(1, proxy.size.width - thumbDiameter)
            let progress = normalizedProgress
            let centerX = thumbDiameter / 2 + usable * progress

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(InkPalette.secondary.opacity(0.24))
                    .frame(height: trackHeight)
                Capsule()
                    .fill(sliderAccent)
                    .frame(width: centerX, height: trackHeight)
                Circle()
                    .fill(Color.white)
                    .overlay {
                        Circle()
                            .strokeBorder(sliderAccent, lineWidth: 1.5)
                    }
                    .frame(width: thumbDiameter, height: thumbDiameter)
                    .offset(x: centerX - thumbDiameter / 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard isEnabled else { return }
                        lastPointerInteraction = Date()
                        setKeyboardFocusVisible(false)
                        isDragging = true
                        update(
                            forX: gesture.location.x,
                            availableWidth: proxy.size.width
                        )
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .frame(width: width, height: 20)
        .opacity(isEnabled ? 1 : 0.45)
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .overlay {
            if drawsFocusRing && keyboardFocusVisible && !isDragging {
                // A 35% ink ring composites to roughly 1.4:1 on chrome, which
                // is effectively invisible. Use the warm link ink at full
                // strength so the slider has a 3:1+ keyboard focus indicator.
                RoundedRectangle(cornerRadius: 6)
                    .stroke(InkPalette.link, lineWidth: 2)
                    .padding(-4)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: isFocused) { _, focused in
            guard focused else {
                setKeyboardFocusVisible(false)
                return
            }
            let pointerWasRecent = Date().timeIntervalSince(lastPointerInteraction) < 0.35
            setKeyboardFocusVisible(!pointerWasRecent)
        }
        .onKeyPress(.leftArrow) { noteKeyboardInteraction(); adjust(by: -1); return .handled }
        .onKeyPress(.rightArrow) { noteKeyboardInteraction(); adjust(by: 1); return .handled }
        .onKeyPress(.home) { noteKeyboardInteraction(); onValueChanged(range.lowerBound); return .handled }
        .onKeyPress(.end) { noteKeyboardInteraction(); onValueChanged(range.upperBound); return .handled }
        .accessibilityElement(children: .ignore)
        .accessibilityRepresentation {
            Slider(
                value: Binding(
                    get: { value },
                    set: { onValueChanged(clamped($0)) }
                ),
                in: range
            )
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(accessibilityValue)
            .accessibilityIdentifier(accessibilityIdentifier)
        }
        .help(help ?? "")
    }

    /// Warm action ink, not the primary text ink. In dark mode primary is
    /// near-white, which would erase the white thumb core; the link ink is the
    /// same deep brown in light and a lighter warm tone in dark.
    private var sliderAccent: Color {
        InkPalette.link
    }

    private var normalizedProgress: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    private func update(forX x: CGFloat, availableWidth: CGFloat) {
        let usable = max(1, availableWidth - thumbDiameter)
        let fraction = min(max((x - thumbDiameter / 2) / usable, 0), 1)
        let span = range.upperBound - range.lowerBound
        onValueChanged(clamped(range.lowerBound + span * Double(fraction)))
    }

    private func noteKeyboardInteraction() {
        setKeyboardFocusVisible(true)
    }

    private func setKeyboardFocusVisible(_ visible: Bool) {
        if keyboardFocusVisible != visible {
            keyboardFocusVisible = visible
        }
        if keyboardFocus?.wrappedValue != visible {
            keyboardFocus?.wrappedValue = visible
        }
    }

    private func adjust(by delta: Double) {
        onValueChanged(clamped(value + delta * max(step, 0.001)))
    }

    private func clamped(_ candidate: Double) -> Double {
        let bounded = min(max(candidate, range.lowerBound), range.upperBound)
        guard step > 0 else { return bounded }
        let snapped = range.lowerBound + ((bounded - range.lowerBound) / step).rounded() * step
        return min(max(snapped, range.lowerBound), range.upperBound)
    }
}
