import AVFoundation
import Testing
@testable import ImageGallery

struct PlaybackSeekWindowTests {
    private func span(_ start: Double, _ length: Double) -> CMTimeRange {
        CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                    duration: CMTime(seconds: length, preferredTimescale: 600))
    }

    @Test func knownLengthIsNotEvidenceOfSeekability() {
        #expect(PlaybackSeekWindow(duration: 10, ranges: []).bounds == nil)
        #expect(PlaybackSeekWindow(duration: .infinity, ranges: [span(0, 1)]).bounds == nil)
        #expect(PlaybackSeekWindow(duration: 10, ranges: [.invalid, span(1, 0), span(11, 1)]).target(2) == nil)
    }

    @Test func partialRangesExcludeGapsAndClampToDuration() {
        let window = PlaybackSeekWindow(duration: 15, ranges: [span(9, 10), span(2, 3)])
        #expect(window.bounds == 2...15)
        #expect(window.target(0) == 2)
        #expect(window.target(6) == 5)
        #expect(window.target(8) == 9)
        #expect(window.target(10) == 10)
        #expect(window.target(19) == 15)
        #expect(window.target(.nan) == nil)
    }
}
