import AppKit
import AVFoundation
import SwiftUI

struct MediaPlayerLayerView: NSViewRepresentable {
    let player: AVPlayer
    let display: VideoDisplayState

    func makeNSView(context: Context) -> PlayerSurface {
        let view = PlayerSurface()
        view.playerLayer.player = player
        display.attach(view.playerLayer)
        return view
    }

    func updateNSView(_ view: PlayerSurface, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }

    static func dismantleNSView(_ view: PlayerSurface, coordinator: ()) {
        PerformanceMetricsRecorder.shared.sampleGridMemory("videoDetachStart")
        view.playerLayer.player = nil
        PerformanceMetricsRecorder.shared.sampleGridMemory("videoDetachEnd")
    }

    final class PlayerSurface: NSView {
        let playerLayer = AVPlayerLayer()

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
            playerLayer.videoGravity = .resizeAspect
            layer?.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) { nil }

        override func layout() {
            super.layout()
            // SwiftUI already animates the inspector's canvas width. A second
            // implicit layer animation would make the video trail that layout.
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            playerLayer.frame = bounds
            CATransaction.commit()
        }
    }
}
