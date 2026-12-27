import AVFoundation
import Testing
@testable import ImageGallery

struct MediaPlaybackTimeTests {
    @Test func inspectorMatchesPlayerAndOmitsUnknownAttributes() {
        for duration in [14.9, 3599, 3601, 36000] {
            let text = MediaPlaybackTime.durationLabel(duration)
            #expect(text != nil && MediaPlaybackTime.label(position: 0, duration: duration).hasSuffix(" / " + (text ?? "")))
        }
        for duration in [Double.nan, .infinity, 0, -1, .greatestFiniteMagnitude] {
            #expect(MediaPlaybackTime.durationLabel(duration) == nil)
        }
        let url = URL(fileURLWithPath: "/tmp/video.mov")
        let video = PlaybackFileInfo(url: url, duration: 15, size: CGSize(width: 720, height: 1280))
        #expect(video.dimensions?.width == 720)
        #expect(video.dimensions?.height == 1280)
        #expect(PlaybackFileInfo(url: url, duration: 15, size: .zero).dimensions == nil)
    }

    @Test func timecodeReservesHoursFromTheStart() {
        #expect(MediaPlaybackTime.label(position: 59.9, duration: 61) == "00:59 / 01:01")
        #expect(MediaPlaybackTime.label(position: 3599, duration: 3601) == "0:59:59 / 1:00:01")
        #expect(MediaPlaybackTime.label(position: 3600, duration: 3601) == "1:00:00 / 1:00:01")
        #expect(MediaPlaybackTime.label(position: 0, duration: 36000) == "00:00:00 / 10:00:00")
        #expect(MediaPlaybackTime.label(position: 80, duration: 60) == "01:00 / 01:00")
        #expect(MediaPlaybackTime.label(position: 65, duration: .nan) == "01:05 / --:--")
        #expect(MediaPlaybackTime.label(position: .infinity, duration: 0) == "00:00 / --:--")
        #expect(MediaPlaybackTime.label(position: .greatestFiniteMagnitude, duration: .infinity) == "00:00 / --:--")
    }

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
