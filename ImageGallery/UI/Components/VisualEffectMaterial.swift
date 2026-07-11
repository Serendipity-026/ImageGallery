//
//  VisualEffectMaterial.swift
//  ImageGallery
//
//  SwiftUI bridge for AppKit visual-effect material surfaces.
//

import SwiftUI
import AppKit

/// Wraps `NSVisualEffectView` when SwiftUI materials do not expose the needed AppKit controls.
struct VisualEffectMaterial: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let state: NSVisualEffectView.State
    let blendingMode: NSVisualEffectView.BlendingMode

    init(
        material: NSVisualEffectView.Material = .popover,
        state: NSVisualEffectView.State = .followsWindowActiveState,
        blendingMode: NSVisualEffectView.BlendingMode = .withinWindow
    ) {
        self.material = material
        self.state = state
        self.blendingMode = blendingMode
    }

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.state = state
        view.blendingMode = blendingMode
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.state = state
        nsView.blendingMode = blendingMode
    }
}
