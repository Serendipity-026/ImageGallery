//
//  PopoverChrome.swift
//  ImageGallery
//
//  Shared AppKit chrome helper for popover host views.
//

import AppKit

extension NSVisualEffectView {
    /// Returns a configured visual-effect host for popover content.
    static func popoverHost() -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .popover
        v.state = .followsWindowActiveState
        v.blendingMode = .withinWindow
        v.wantsLayer = true
        v.layer?.cornerRadius = PopoverStyle.hostCornerRadius
        v.layer?.borderWidth = PopoverStyle.hostBorderWidth  // 0.5pt
        v.layer?.borderColor = NSColor.separatorColor.cgColor
        return v
    }
}
