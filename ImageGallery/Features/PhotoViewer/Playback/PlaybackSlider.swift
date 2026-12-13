import AppKit
import SwiftUI

/// Native AppKit slider with an entirely custom cell: AppKit retains keyboard,
/// VoiceOver and pointer tracking while no system glass is drawn on press.
struct PlaybackSlider: NSViewRepresentable {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let label: String
    let identifier: String
    var onEditingChanged: (Bool) -> Void = { _ in }
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeNSView(context: Context) -> RoundPlaybackSlider {
        let slider = RoundPlaybackSlider(frame: .zero)
        slider.cell = RoundPlaybackSliderCell()
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.changed(_:))
        slider.isContinuous = true
        slider.focusRingType = .none
        slider.onEditingChanged = { [weak coordinator = context.coordinator] editing in
            coordinator?.parent.onEditingChanged(editing)
        }
        return slider
    }

    func updateNSView(_ slider: RoundPlaybackSlider, context: Context) {
        context.coordinator.parent = self
        slider.minValue = range.lowerBound
        slider.maxValue = range.upperBound
        slider.doubleValue = min(max(value, range.lowerBound), range.upperBound)
        slider.isEnabled = isEnabled
        slider.reduceMotion = reduceMotion || reduceMotionOverride
        slider.setAccessibilityLabel(label)
        slider.setAccessibilityIdentifier(identifier)
        slider.needsDisplay = true
    }

    final class Coordinator: NSObject {
        var parent: PlaybackSlider
        init(parent: PlaybackSlider) { self.parent = parent }

        @objc func changed(_ sender: RoundPlaybackSlider) {
            // Keyboard and accessibility actions have no mouse tracking session.
            if !sender.isTrackingPointer { parent.onEditingChanged(true) }
            parent.value = sender.doubleValue
            if !sender.isTrackingPointer { parent.onEditingChanged(false) }
        }
    }
}

@MainActor protocol PlaybackSliderKeyboardHandling: AnyObject {
    func handlePlaybackSliderKey(_ event: NSEvent) -> Bool
}

final class RoundPlaybackSlider: NSSlider, PlaybackSliderKeyboardHandling {
    var onEditingChanged: ((Bool) -> Void)?
    var isTrackingPointer = false
    var reduceMotion = false

    static func thumbDiameter(pressed: Bool, reduceMotion: Bool) -> CGFloat {
        pressed && !reduceMotion ? 14.4 : 12
    }

    private var showsKeyboardFocus = false
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 20) }
    override var acceptsFirstResponder: Bool { isEnabled }

    func handlePlaybackSliderKey(_ event: NSEvent) -> Bool {
        guard isEnabled, event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else { return false }
        let step = maxValue - minValue <= 1 ? 0.05 : 1.0
        switch event.keyCode {
        case 123, 125: doubleValue = max(minValue, doubleValue - step)
        case 124, 126: doubleValue = min(maxValue, doubleValue + step)
        case 115: doubleValue = minValue
        case 119: doubleValue = maxValue
        default: return false
        }
        showsKeyboardFocus = true
        sendAction(action, to: target)
        needsDisplay = true
        return true
    }

    override func keyDown(with event: NSEvent) {
        if !handlePlaybackSliderKey(event) { super.keyDown(with: event) }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if showsKeyboardFocus && window?.firstResponder === self {
            NSColor.keyboardFocusIndicatorColor.setStroke()
            let ring = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 5, yRadius: 5)
            ring.lineWidth = 2
            ring.stroke()
        }
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        showsKeyboardFocus = !isTrackingPointer
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        showsKeyboardFocus = false
        needsDisplay = true
        return super.resignFirstResponder()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled, let sliderCell = cell as? RoundPlaybackSliderCell else { return }
        isTrackingPointer = true
        showsKeyboardFocus = false
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        let thumbRect = sliderCell.knobRect(flipped: isFlipped).insetBy(dx: -5, dy: -5)
        sliderCell.thumbPressed = thumbRect.contains(point)
        onEditingChanged?(true)
        needsDisplay = true
        super.mouseDown(with: event)
        isTrackingPointer = false
        sliderCell.thumbPressed = false
        needsDisplay = true
        onEditingChanged?(false)
    }
}

private final class RoundPlaybackSliderCell: NSSliderCell {
    var thumbPressed = false

    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let knob = knobRect(flipped: flipped)
        let start = rect.minX + knob.width / 2
        let end = max(start, rect.maxX - knob.width / 2)
        let track = NSRect(x: start, y: rect.midY - 1.5, width: end - start, height: 3)
        InkPalette.secondaryNSColor.withAlphaComponent(0.24).setFill()
        NSBezierPath(roundedRect: track, xRadius: 1.5, yRadius: 1.5).fill()
        let filled = NSRect(x: start, y: track.minY, width: max(0, min(end, knob.midX) - start), height: 3)
        InkPalette.linkNSColor.setFill()
        NSBezierPath(roundedRect: filled, xRadius: 1.5, yRadius: 1.5).fill()
    }

    override func drawKnob(_ knobRect: NSRect) {
        let reduceMotion = (controlView as? RoundPlaybackSlider)?.reduceMotion ?? false
        let size = RoundPlaybackSlider.thumbDiameter(pressed: thumbPressed, reduceMotion: reduceMotion)
        let circle = NSRect(x: knobRect.midX - size / 2, y: knobRect.midY - size / 2, width: size, height: size)
        InkPalette.primaryNSColor.setFill()
        NSBezierPath(ovalIn: circle).fill()
    }
}
