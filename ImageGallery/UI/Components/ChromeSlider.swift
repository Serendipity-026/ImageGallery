//
//  ChromeSlider.swift
//  ImageGallery
//
//  Thin track slider that keeps the native slider's accessibility contract
//  (AXSlider, value, adjustable actions) while drawing the product ink colors.
//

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
    let onValueChanged: (Double) -> Void

    @State private var isDragging = false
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
        self.onValueChanged = onValueChanged
    }

    var body: some View {
        GeometryReader { proxy in
            let usable = max(1, proxy.size.width - thumbDiameter)
            let progress = normalizedProgress
            let centerX = thumbDiameter / 2 + usable * progress

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(InkPalette.secondary.opacity(0.42))
                    .frame(height: trackHeight)
                Capsule()
                    .fill(InkPalette.primary)
                    .frame(width: centerX, height: trackHeight)
                Circle()
                    .fill(InkPalette.primary)
                    .frame(width: thumbDiameter, height: thumbDiameter)
                    .offset(x: centerX - thumbDiameter / 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard isEnabled else { return }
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
            if isFocused && !isDragging {
                RoundedRectangle(cornerRadius: 5)
                    .stroke(InkPalette.primary.opacity(0.35), lineWidth: 1)
                    .padding(-4)
            }
        }
        .onKeyPress(.leftArrow) { adjust(by: -1); return .handled }
        .onKeyPress(.rightArrow) { adjust(by: 1); return .handled }
        .onKeyPress(.home) { onValueChanged(range.lowerBound); return .handled }
        .onKeyPress(.end) { onValueChanged(range.upperBound); return .handled }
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
