import AVFoundation
import Testing
@testable import ImageGallery

struct MediaPlaybackTimeTests {
    @Test func invalidDurationDoesNotDiscardElapsedPlayback() {
        for duration in [Double.nan, .infinity, -.infinity, -1, 0] {
            #expect(MediaPlaybackTime.knownDuration(duration) == nil)
            #expect(MediaPlaybackTime.elapsedPosition(12, duration: duration) == 12)
            #expect(MediaPlaybackTime.sliderPosition(12, duration: duration) == 0.001)
        }
        #expect(MediaPlaybackTime.knownDuration(0.0005) == 0.0005)
    }

    @Test func unknownDurationPreservesElapsedTimeAndBoundsSlider() {
        #expect(MediaPlaybackTime.elapsedPosition(42, duration: 0) == 42)
        #expect(MediaPlaybackTime.elapsedPosition(42, duration: .infinity) == 42)
        #expect(MediaPlaybackTime.sliderPosition(42, duration: 0) == 0.001)
    }

    @Test func knownDurationAndInvalidPositionsStayInRange() {
        #expect(MediaPlaybackTime.elapsedPosition(17, duration: 15) == 15)
        #expect(MediaPlaybackTime.sliderPosition(-2, duration: 15) == 0)
        #expect(MediaPlaybackTime.elapsedPosition(.nan, duration: 15) == 0)
        #expect(MediaPlaybackTime.sliderPosition(8, duration: 15) == 8)
    }
}

struct MediaPlaybackActivityTests {
    @Test func activeAndWaitingPlayRequestsCanBePaused() {
        #expect(MediaPlaybackActivity.shouldPause(status: .waitingToPlayAtSpecifiedRate, rate: 0))
        #expect(MediaPlaybackActivity.shouldPause(status: .playing, rate: 1))
        #expect(MediaPlaybackActivity.shouldPause(status: .paused, rate: 1))
        #expect(!MediaPlaybackActivity.shouldPause(status: .paused, rate: 0))
    }
}

struct PlaybackFailureRoutingTests {
    @Test func onlyCurrentPlayerItemMatchesFailureNotification() {
        let asset = AVURLAsset(url: URL(fileURLWithPath: "/tmp/imagegallery-routing-test.mp4"))
        let old = AVPlayerItem(asset: asset)
        let current = AVPlayerItem(asset: asset)
        #expect(PlaybackFailureRouting.matchesCurrentItem(current, currentItem: current))
        #expect(!PlaybackFailureRouting.matchesCurrentItem(old, currentItem: current))
        #expect(!PlaybackFailureRouting.matchesCurrentItem(current, currentItem: nil))
        #expect(!PlaybackFailureRouting.matchesCurrentItem(nil, currentItem: current))
        #expect(!PlaybackFailureRouting.matchesCurrentItem("invalid", currentItem: current))
    }
}
