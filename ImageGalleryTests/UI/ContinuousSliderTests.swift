import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct ContinuousSliderTests {
    @Test func reduceMotionPreservesThumbSizeDuringTracking() {
        let normal = ContinuousSliderControl.thumbDiameter(pressed: false, reduceMotion: false)
        #expect(ContinuousSliderControl.thumbDiameter(pressed: true, reduceMotion: true) == normal)
        #expect(ContinuousSliderControl.thumbDiameter(pressed: true, reduceMotion: false) > normal)
    }

    @Test func shortSeekWindowUsesSecondsAndDoesNotResubmitAtBoundary() {
        let control = ContinuousSliderControl()
        let counter = ActionCount()
        control.target = counter
        control.action = #selector(ActionCount.changed(_:))
        control.minValue = 2
        control.maxValue = 2.75
        control.doubleValue = 2.5
        control.step = 1
        #expect(control.accessibilityPerformIncrement())
        #expect(control.doubleValue == 2.75)
        #expect(control.accessibilityPerformIncrement())
        #expect(counter.count == 1)
        #expect(control.accessibilityPerformDecrement())
        #expect(control.doubleValue == 2)
        #expect(counter.count == 2)
        control.isEnabled = false
        #expect(!control.accessibilityPerformIncrement())
        #expect(control.doubleValue == 2)
        #expect(counter.count == 2)
    }

    @Test func fractionalVolumeStepsReachExactEndpoints() {
        let control = ContinuousSliderControl()
        control.minValue = 0
        control.maxValue = 1
        control.step = 0.05
        control.doubleValue = 0
        for _ in 0..<20 { _ = control.accessibilityPerformIncrement() }
        #expect(control.doubleValue == 1)
        for _ in 0..<20 { _ = control.accessibilityPerformDecrement() }
        #expect(control.doubleValue == 0)
    }

    private final class ActionCount: NSObject {
        var count = 0
        @objc func changed(_ sender: NSSlider) { count += 1 }
    }
}
