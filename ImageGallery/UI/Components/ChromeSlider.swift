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
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let width: CGFloat
    let accessibilityLabel: String
    let accessibilityValue: String
    let accessibilityIdentifier: String
    var help: String? = nil
    var keyboardFocus: Binding<Bool>? = nil
    var pointerValue: (Double) -> Double = { $0 }

    var body: some View {
        ContinuousSlider(
            value: $value,
            range: range,
            step: step,
            label: accessibilityLabel,
            identifier: accessibilityIdentifier,
            valueDescription: accessibilityValue,
            keyboardFocus: keyboardFocus,
            pointerValue: { raw in
                let snapped = range.lowerBound + ((raw - range.lowerBound) / step).rounded() * step
                return pointerValue(min(max(snapped, range.lowerBound), range.upperBound))
            }
        )
        .frame(width: width, height: LayoutMetrics.compactControlHeight)
        .help(help ?? "")
    }
}
