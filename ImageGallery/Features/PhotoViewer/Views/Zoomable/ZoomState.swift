//
//  ZoomState.swift
//  ImageGallery
//
//  Large-photo zoom state: fit, actual size, custom scale, and pan offset.
//

import CoreGraphics
import Foundation
import SwiftUI

/// Large-photo zoom state.
struct ZoomState: Equatable, Sendable {
    enum Mode: Equatable, Sendable {
        case fit
        case actualSize
        case custom
    }

    var mode: Mode = .fit
    var scale: CGFloat = 1.0
    var panOffset: CGSize = .zero
    var lastScale: CGFloat = 1.0

    /// Whether chrome navigation and swipe gestures should yield to panning.
    var isZoomed: Bool { scale > 1.01 }

    /// Zoom percentage text shown in the chrome.
    var percentText: String {
        let pct = Int((scale * 100).rounded())
        if mode == .fit { return "Fit" }
        // This is 1:1 for the bounded browsing preview, never a claim that
        // the camera original has been decoded at 100% quality.
        if mode == .actualSize { return "1:1" }
        if pct % 100 == 0 { return "\(pct)%" }
        return "\(pct)%"
    }

    /// Switches to fit mode and clears pan.
    mutating func resetToFit() {
        mode = .fit
        scale = 1.0
        panOffset = .zero
        lastScale = 1.0
    }

    /// Switches to actual-size mode and clears pan.
    mutating func resetToActualSize() {
        mode = .actualSize
        scale = 1.0
        panOffset = .zero
        lastScale = 1.0
    }
}
