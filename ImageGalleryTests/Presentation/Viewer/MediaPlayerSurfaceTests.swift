import AppKit
import QuartzCore
import Testing
@testable import ImageGallery

@MainActor
struct MediaPlayerSurfaceTests {
    @Test func resizingTracksTheHostWithoutAnIndependentLayerAnimation() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let surface = MediaPlayerLayerView.PlayerSurface(frame: window.contentRect(forFrameRect: window.frame))
        window.contentView = surface
        surface.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        defer { window.close() }
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.17)
        surface.setFrameSize(NSSize(width: 300, height: 400))
        surface.layout()
        CATransaction.commit()

        #expect(surface.playerLayer.frame == surface.bounds)
        #expect(surface.playerLayer.animation(forKey: "bounds") == nil)
        #expect(surface.playerLayer.animation(forKey: "position") == nil)
    }
}
