import AppKit
import SwiftUI

/// Native AppKit slider with an entirely custom cell: AppKit retains keyboard,
/// VoiceOver and pointer tracking while no system glass is drawn on press.
struct ContinuousSlider: NSViewRepresentable {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let label: String
    let identifier: String
    var valueDescription: String? = nil
    var acceptsMediaShortcuts = false
    var keyboardFocus: Binding<Bool>? = nil
    var pointerValue: (Double) -> Double = { $0 }
    var onPointerDrag: (() -> Void)? = nil
    var onPointerHover: ((CGFloat?) -> Void)? = nil
    var onEditingChanged: (Bool) -> Void = { _ in }
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeNSView(context: Context) -> ContinuousSliderControl {
        let slider = ContinuousSliderControl(frame: .zero)
        slider.cell = ContinuousSliderControlCell()
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.changed(_:))
        slider.isContinuous = true
        slider.focusRingType = .none
        slider.onEditingChanged = { [weak coordinator = context.coordinator] editing in
            coordinator?.parent.onEditingChanged(editing)
        }
        return slider
    }

    func updateNSView(_ slider: ContinuousSliderControl, context: Context) {
        context.coordinator.parent = self
        slider.onPointerDrag = onPointerDrag
        slider.onPointerHover = onPointerHover
        slider.acceptsMediaShortcuts = acceptsMediaShortcuts
        slider.step = step
        slider.strongContrast = contrast == .increased || increaseContrastOverride
        slider.keyboardFocus = keyboardFocus
        slider.minValue = range.lowerBound
        slider.maxValue = range.upperBound
        slider.doubleValue = min(max(value, range.lowerBound), range.upperBound)
        slider.isEnabled = isEnabled
        slider.reduceMotion = reduceMotion || reduceMotionOverride
        slider.setAccessibilityLabel(label)
        slider.setAccessibilityValueDescription(valueDescription)
        slider.setAccessibilityIdentifier(identifier)
        slider.needsDisplay = true
    }

    final class Coordinator: NSObject {
        var parent: ContinuousSlider
        init(parent: ContinuousSlider) { self.parent = parent }

        @objc func changed(_ sender: ContinuousSliderControl) {
            // Keyboard and accessibility actions have no mouse tracking session.
            if !sender.isTrackingPointer { parent.onEditingChanged(true) }
            if sender.isTrackingPointer { sender.doubleValue = parent.pointerValue(sender.doubleValue) }
            parent.value = sender.doubleValue
            if !sender.isTrackingPointer { parent.onEditingChanged(false) }
        }
    }
}

final class ContinuousSliderControl: NSSlider {
    var onPointerDrag: (() -> Void)?
    var onPointerHover: ((CGFloat?) -> Void)?
    private var hoverArea: NSTrackingArea?
    var onEditingChanged: ((Bool) -> Void)?
    private(set) var isTrackingPointer = false
    var reduceMotion = false
    var strongContrast = false
    var acceptsMediaShortcuts = false
    var step = 1.0
    var keyboardFocus: Binding<Bool>?

    static func thumbDiameter(pressed: Bool, reduceMotion: Bool) -> CGFloat {
        pressed && !reduceMotion ? 14 : 12
    }

    private var showsKeyboardFocus = false {
        didSet {
            if oldValue != showsKeyboardFocus { keyboardFocus?.wrappedValue = showsKeyboardFocus }
        }
    }
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: LayoutMetrics.compactControlHeight) }
    override var acceptsFirstResponder: Bool { isEnabled }

    func handleSliderKey(_ event: NSEvent) -> Bool {
        guard isEnabled, event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else { return false }
        let targetValue: Double
        switch event.keyCode {
        case 123, 125: targetValue = doubleValue - step
        case 124, 126: targetValue = doubleValue + step
        case 115: targetValue = minValue
        case 119: targetValue = maxValue
        default: return false
        }
        showsKeyboardFocus = true
        needsDisplay = true
        applyStep(targetValue)
        return true
    }

    private func applyStep(_ value: Double) {
        guard isEnabled else { return }
        // Fractional steps can land a few ulps short of the endpoint.
        let epsilon = min(step * 1e-8, (maxValue - minValue) / 2)
        let next = value <= minValue + epsilon ? minValue : (value >= maxValue - epsilon ? maxValue : value)
        guard next != doubleValue else { return }
        doubleValue = next
        sendAction(action, to: target)
    }

    override func accessibilityPerformIncrement() -> Bool {
        guard isEnabled else { return false }
        applyStep(doubleValue + step)
        return true
    }

    override func accessibilityPerformDecrement() -> Bool {
        guard isEnabled else { return false }
        applyStep(doubleValue - step)
        return true
    }

    override func keyDown(with event: NSEvent) {
        if !handleSliderKey(event) { super.keyDown(with: event) }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard isEnabled else {
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current?.cgContext.setAlpha(0.45)
            super.draw(dirtyRect)
            return
        }
        super.draw(dirtyRect)
        if keyboardFocus == nil && showsKeyboardFocus && window?.firstResponder === self {
            InkPalette.linkNSColor.setStroke()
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

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        hoverArea = nil
        guard onPointerHover != nil else { return }
        let area = NSTrackingArea(rect: .zero, options: [.activeInKeyWindow, .inVisibleRect,
            .mouseEnteredAndExited, .mouseMoved], owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseMoved(with event: NSEvent) {
        onPointerHover?(isEnabled ? convert(event.locationInWindow, from: nil).x : nil)
        super.mouseMoved(with: event)
    }
    override func mouseExited(with event: NSEvent) { onPointerHover?(nil) }

    // Use ordinary responder events for live previews. A modal cell tracking
    // loop can defer player callbacks and SwiftUI redraws until mouse-up.
    private func moveThumb(_ event: NSEvent) {
        let x = convert(event.locationInWindow, from: nil).x
        let inset = (cell as? NSSliderCell)?.knobRect(flipped: isFlipped).width ?? 14
        let fraction = min(1, max(0, (x - inset / 2) / max(1, bounds.width - inset)))
        doubleValue = minValue + fraction * (maxValue - minValue)
        sendAction(action, to: target)
    }

    override func mouseDragged(with event: NSEvent) {
        guard isTrackingPointer, let onPointerDrag else { super.mouseDragged(with: event); return }
        moveThumb(event)
        onPointerDrag()
    }

    override func mouseUp(with event: NSEvent) {
        guard isTrackingPointer, onPointerDrag != nil else { super.mouseUp(with: event); return }
        moveThumb(event)
        let point = convert(event.locationInWindow, from: nil)
        onPointerHover?(bounds.contains(point) ? point.x : nil)
        endPointerEdit()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled, let sliderCell = cell as? ContinuousSliderControlCell else { return }
        isTrackingPointer = true
        showsKeyboardFocus = false
        window?.makeFirstResponder(self)
        sliderCell.thumbPressed = true
        onEditingChanged?(true)
        needsDisplay = true
        if onPointerDrag != nil {
            moveThumb(event)
            return
        }
        super.mouseDown(with: event)
        endPointerEdit()
    }

    private func endPointerEdit() {
        isTrackingPointer = false
        (cell as? ContinuousSliderControlCell)?.thumbPressed = false
        needsDisplay = true
        onEditingChanged?(false)
    }
}

private final class ContinuousSliderControlCell: NSSliderCell {
    var thumbPressed = false

    override func drawBar(inside rect: NSRect, flipped: Bool) {
        let knob = knobRect(flipped: flipped)
        let start = rect.minX + knob.width / 2
        let end = max(start, rect.maxX - knob.width / 2)
        let strong = (controlView as? ContinuousSliderControl)?.strongContrast == true
        let height: CGFloat = strong ? 4 : 3
        let track = NSRect(x: start, y: knob.midY - height / 2, width: end - start, height: height)
        InkPalette.secondaryNSColor.withAlphaComponent(strong ? 0.75 : 0.32).setFill()
        NSBezierPath(roundedRect: track, xRadius: height / 2, yRadius: height / 2).fill()
        let filled = NSRect(x: start, y: track.minY, width: max(0, min(end, knob.midX) - start), height: height)
        InkPalette.linkNSColor.setFill()
        NSBezierPath(roundedRect: filled, xRadius: height / 2, yRadius: height / 2).fill()
    }

    override func drawKnob(_ knobRect: NSRect) {
        let reduceMotion = (controlView as? ContinuousSliderControl)?.reduceMotion ?? false
        let size = ContinuousSliderControl.thumbDiameter(pressed: thumbPressed, reduceMotion: reduceMotion)
        let circle = NSRect(x: knobRect.midX - size / 2, y: knobRect.midY - size / 2, width: size, height: size)
        (thumbPressed ? InkPalette.linkNSColor : InkPalette.primaryNSColor).setFill()
        NSBezierPath(ovalIn: circle).fill()
    }
}
