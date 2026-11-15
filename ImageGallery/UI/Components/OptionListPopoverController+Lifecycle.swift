//
//  OptionListPopoverController+Lifecycle.swift
//  ImageGallery
//
//  Row creation and selection-state refresh helpers.
//

import AppKit

extension OptionListPopoverController {
    /// Creates one option row with stable spacing for selected and unselected states.
    func makeOptionItem(for item: T) -> NSView {
        let rowView = OptionItemView(item: item)
        rowView.translatesAutoresizingMaskIntoConstraints = false
        rowView.wantsLayer = true

        let isSelected = item == currentItem

        let bgLayer = CALayer()
        bgLayer.cornerRadius = 4
        rowView.layer?.addSublayer(bgLayer)
        rowView.selectionBackgroundLayer = bgLayer

        let icon = NSImageView(image: NSImage(systemSymbolName: item.iconName, accessibilityDescription: nil) ?? NSImage())
        icon.imageScaling = .scaleProportionallyDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.setContentHuggingPriority(.required, for: .horizontal)

        let label = NSTextField(labelWithString: item.displayName)
        label.font = NSFont.systemFont(ofSize: 13)
        label.translatesAutoresizingMaskIntoConstraints = false

        let checkmark = NSTextField(labelWithString: "✓")
        checkmark.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        checkmark.textColor = .controlAccentColor
        checkmark.translatesAutoresizingMaskIntoConstraints = false

        rowView.iconView = icon
        rowView.labelView = label
        rowView.checkmarkView = checkmark

        applySelectionVisuals(isSelected: isSelected, bgLayer: bgLayer,
                              icon: icon, label: label, checkmark: checkmark)

        rowView.addSubview(icon)
        rowView.addSubview(label)
        rowView.addSubview(checkmark)

        let click = NSClickGestureRecognizer(target: self, action: #selector(handleItemClick(_:)))
        rowView.addGestureRecognizer(click)

        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: rowView.leadingAnchor, constant: 4),
            icon.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 16),
            icon.heightAnchor.constraint(equalToConstant: 16),

            label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            label.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),

            checkmark.trailingAnchor.constraint(equalTo: rowView.trailingAnchor, constant: -4),
            checkmark.centerYAnchor.constraint(equalTo: rowView.centerYAnchor),
            checkmark.widthAnchor.constraint(equalToConstant: 16),

            rowView.heightAnchor.constraint(equalToConstant: 28),
            rowView.widthAnchor.constraint(greaterThanOrEqualToConstant: minWidth)
        ])

        return rowView
    }

    /// Applies the selected or unselected visual state to a row.
    func applySelectionVisuals(isSelected: Bool,
                               bgLayer: CALayer,
                               icon: NSImageView,
                               label: NSTextField,
                               checkmark: NSTextField) {
        bgLayer.backgroundColor = isSelected
            ? NSColor.controlAccentColor.withAlphaComponent(
                increaseContrastOverride ? 0.22 : 0.06
            ).cgColor
            : nil
        icon.contentTintColor = isSelected ? .controlAccentColor : .labelColor
        label.textColor = isSelected ? .controlAccentColor : .labelColor
        checkmark.isHidden = !isSelected
    }

    /// Refreshes every rendered row after `currentItem` changes.
    func refreshSelectionVisuals() {
        for row in stackView.arrangedSubviews {
            guard let typed = row as? OptionItemView<T>,
                  let bgLayer = typed.selectionBackgroundLayer,
                  let icon = typed.iconView,
                  let label = typed.labelView,
                  let checkmark = typed.checkmarkView else { continue }
            applySelectionVisuals(
                isSelected: typed.item == currentItem,
                bgLayer: bgLayer,
                icon: icon,
                label: label,
                checkmark: checkmark
            )
        }
    }}
