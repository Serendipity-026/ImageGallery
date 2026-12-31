import AVFoundation
import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct AudioPreviewTests {
    private func fixture() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8000, channels: 2))
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 24000))
        buffer.frameLength = buffer.frameCapacity
        let channels = try #require(buffer.floatChannelData)
        for i in 0..<24000 {
            channels[0][i] = 0
            channels[1][i] = 0
        }
        try file.write(from: buffer)
        return url
    }

    @Test func stereoDurationAndCoverCache() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let image = try #require(await AudioThumbnailGenerator.image(at: url, maxPixelSize: 360))
        let info = try #require(AudioThumbnailGenerator.details(of: image))
        #expect(!info.embedded)
        #expect(info.duration == 3)
        #expect(await AudioThumbnailGenerator.image(at: url, maxPixelSize: 360) === image)
    }

    @Test func silentDragCommitsOnceAndResumesSelectedSpeed() async throws {
        let url = try fixture()
        defer { try? FileManager.default.removeItem(at: url) }
        let session = MediaPlaybackSession()
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        for _ in 0..<100 {
            if session.seekWindow.bounds != nil { break }
            try await Task.sleep(for: .milliseconds(40))
        }
        try #require(session.phase == .ready && session.seekWindow.bounds != nil)
        session.setPlaybackRate(1.5)
        session.togglePlayback()
        session.editPosition(true)
        for time in [2.5, 1.0, 1.75] {
            session.updatePreview(time)
            session.previewScrub(video: false)
        }
        #expect(session.time == 1.75)
        #expect(session.player.rate == 0)
        #expect(session.player.currentTime().seconds < 1)
        session.editPosition(false)
        for _ in 0..<100 {
            if !session.isSeeking { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(session.player.rate == 1.5)
        #expect(session.player.currentTime().seconds >= 1.74)
    }

    @Test func wholeSecondDisplayDoesNotShiftSeeking() {
        #expect(MediaPlaybackTime.durationLabel(14.999) == "00:15")
        #expect(MediaPlaybackTime.label(position: 14.999, duration: 14.999) == "00:15 / 00:15")
        #expect(MediaPlaybackTime.previewLabel(14.999, duration: 14.999) == "00:15")
        #expect(MediaPlaybackTime.sliderPosition(15, duration: 14.999) == 14.999)
    }
}
