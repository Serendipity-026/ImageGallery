//
//  PopoverItemFactory+CheckItem.swift
//  ImageGallery
//
//  Checkbox rows and one-column list containers for popovers.
//

import AppKit

extension PopoverItemFactory {
    // MARK: - Checkbox + Label Item

    /// Creates a borderless checkbox row whose label remains readable in both states.
    static func makeCheckItem(
        label: String,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> NSButton {
        let button = ClosureButton(title: label, action: action)
        button.setButtonType(.switch)
        button.state = isOn ? .on : .off
        button.isBordered = false
        button.contentTintColor = .labelColor
        button.cell?.lineBreakMode = .byTruncatingMiddle
        button.cell?.truncatesLastVisibleLine = true
        return button
    }

    // MARK: - One-Column Checkbox List

    /// Packs checkbox rows into a compact vertical list.
    static func makeOneColumnCheckList<T: AnyObject, Button: NSButton>(
        items: [T],
        itemBuilder: (T) -> Button
    ) -> NSView {
        let vStack = NSStackView()
        vStack.orientation = .vertical
        vStack.alignment = .leading
        vStack.distribution = .fill
        vStack.spacing = 2
        vStack.translatesAutoresizingMaskIntoConstraints = false
        for item in items {
            vStack.addArrangedSubview(itemBuilder(item))
        }
        return vStack
    }}
