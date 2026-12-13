import CoreGraphics
import Testing
@testable import ImageGallery

struct ToolbarMagnetismTests {
    @Test func movementStaysWithinItsControlAndUsesItsCenter() {
        let size = CGSize(width: 120, height: 32)
        #expect(ToolbarMagnetism.offset(location: CGPoint(x: 60, y: 16), size: size, isEnabled: true, reduceMotion: false) == .zero)
        let offset = ToolbarMagnetism.offset(location: CGPoint(x: 120, y: 0), size: size, isEnabled: true, reduceMotion: false)
        #expect(offset == CGSize(width: 1.5, height: -1.5))
    }

    @Test func movementIsDisabledForReducedMotionAndUnavailableControls() {
        let size = CGSize(width: 32, height: 32)
        let point = CGPoint(x: 32, y: 32)
        #expect(ToolbarMagnetism.offset(location: point, size: size, isEnabled: false, reduceMotion: false) == .zero)
        #expect(ToolbarMagnetism.offset(location: point, size: size, isEnabled: true, reduceMotion: true) == .zero)
        #expect(ToolbarMagnetism.offset(location: nil, size: size, isEnabled: true, reduceMotion: false) == .zero)
    }
}
