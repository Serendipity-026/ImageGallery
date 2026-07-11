//
//  PopoverItemFactory+ClosureButton.swift
//  ImageGallery
//
//  Closure-backed button with lightweight hover feedback.
//

import AppKit

/// Wraps an `NSButton` action in a closure and provides a subtle hover background.
final class ClosureButton: NSButton {
    private let actionClosure: () -> Void

    /// Background layer shown only while hovering.
    private let hoverBackgroundLayer = CALayer()

    init(title: String, action: @escaping () -> Void) {
        self.actionClosure = action
        super.init(frame: .zero)
        self.title = title
        self.target = self
        self.action = #selector(invoke)

        self.wantsLayer = true
        hoverBackgroundLayer.cornerRadius = 4
        hoverBackgroundLayer.backgroundColor = NSColor.clear.cgColor
        self.layer?.insertSublayer(hoverBackgroundLayer, at: 0)
    }

    required init?(coder: NSCoder) { fatalError("not implemented") }

    @objc private func invoke() { actionClosure() }

    // MARK: - Hover State

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    override func layout() {
        super.layout()
        hoverBackgroundLayer.frame = bounds.insetBy(dx: 1, dy: 1)
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        hoverBackgroundLayer.backgroundColor = NSColor.labelColor
            .withAlphaComponent(0.04).cgColor
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        hoverBackgroundLayer.backgroundColor = NSColor.clear.cgColor
    }
}
