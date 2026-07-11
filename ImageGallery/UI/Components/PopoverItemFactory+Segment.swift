//
//  PopoverItemFactory+Segment.swift
//  ImageGallery
//
//  Segmented popover controls and their active-state styling.
//

import AppKit

extension PopoverItemFactory {
    // MARK: - Segment Row

    /// Creates a horizontal row for equal-width segment buttons.
    static func makeSegmentRow() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = PopoverStyle.segmentGap
        stack.distribution = .fillEqually
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    // MARK: - Icon-Only Segment Item

    /// Creates a borderless icon-only segment item.
    static func makeIconOnlySegmentItem(
        icon: String,
        isActive: Bool,
        iconTintOverride: NSColor? = nil,
        iconSize: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> NSButton {
        let button = ClosureButton(title: "", action: action)
        button.isBordered = false
        button.bezelStyle = .recessed
        applySegmentStyle(button, isActive: isActive, text: nil, symbolName: icon, iconTintOverride: iconTintOverride, iconSize: iconSize)
        return button
    }

    // MARK: - Segment Style

    /// Applies active or inactive colors, optional symbol palettes, and rounded backgrounds.
    static func applySegmentStyle(
        _ button: NSButton,
        isActive: Bool,
        text: String?,
        symbolName: String? = nil,
        iconTintOverride: NSColor? = nil,
        iconSize: CGFloat? = nil
    ) {
        if let text = text {
            let color = isActive ? PopoverStyle.activeTextAppKit : PopoverStyle.inactiveTextAppKit
            button.attributedTitle = NSAttributedString(
                string: text,
                attributes: [
                    .foregroundColor: color,
                    .font: NSFont.systemFont(ofSize: PopoverStyle.itemFontSize, weight: .medium)
                ]
            )
        } else {
            button.attributedTitle = NSAttributedString()
        }

        if let symbol = symbolName {
            let usePalette = iconTintOverride != nil
            let sizeConfig = NSImage.SymbolConfiguration(
                pointSize: iconSize ?? PopoverStyle.iconFontSize,
                weight: .medium
            )
            let finalConfig: NSImage.SymbolConfiguration
            if usePalette {
                let palette: [NSColor] = isActive ? [.white] : [iconTintOverride ?? .secondaryLabelColor]
                let paletteConfig = NSImage.SymbolConfiguration(paletteColors: palette)
                finalConfig = sizeConfig.applying(paletteConfig)
            } else {
                finalConfig = sizeConfig
            }
            let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(finalConfig)
            button.image = img
            button.imageScaling = .scaleProportionallyDown
            button.imagePosition = .imageOnly
            if usePalette {
                button.contentTintColor = nil
            } else {
                let iconColor = isActive ? PopoverStyle.activeTextAppKit : PopoverStyle.inactiveTextAppKit
                button.contentTintColor = iconColor
            }
        } else {
            button.image = nil
        }

        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = PopoverStyle.stateTransitionDuration
        button.wantsLayer = true
        button.layer?.backgroundColor = isActive
            ? PopoverStyle.activeBackgroundAppKit.cgColor
            : NSColor.clear.cgColor
        button.layer?.cornerRadius = PopoverStyle.itemCornerRadius
        button.bezelColor = isActive ? PopoverStyle.activeBackgroundAppKit : .clear
        NSAnimationContext.endGrouping()
    }}
