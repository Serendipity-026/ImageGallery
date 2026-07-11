//
//  OptionListPopoverController+ItemView.swift
//  ImageGallery
//
//  Backing row view used by the option-list popover.
//

import AppKit

/// Stores the represented option and the subviews needed for selection refreshes.
final class OptionItemView<T: OptionListItem>: NSView {  // access-scan: ignore nsobject_mainactor_missing AppKit NSView 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效
    let item: T

    /// Selection background layer, resized during layout.
    var selectionBackgroundLayer: CALayer?

    /// Visual elements updated when the selected option changes.
    var iconView: NSImageView?
    var labelView: NSTextField?
    var checkmarkView: NSTextField?

    init(item: T) {
        self.item = item
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError("not implemented") }

    /// Keeps the selection background inset from the row edges.
    override func layout() {
        super.layout()
        selectionBackgroundLayer?.frame = bounds.insetBy(dx: 2, dy: 2)
    }
}
