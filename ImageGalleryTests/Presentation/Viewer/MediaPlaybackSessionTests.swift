import AppKit
import AVFoundation
import Testing
@testable import ImageGallery

@MainActor
struct MediaPlaybackSessionTests {
    private func pixelBuffer(width: Int, height: Int) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
        #expect(status == kCVReturnSuccess)
        let source = try #require(buffer)
        CVPixelBufferLockBaseAddress(source, [])
        defer { CVPixelBufferUnlockBaseAddress(source, []) }
        let base = try #require(CVPixelBufferGetBaseAddress(source))
        for y in 0..<height {
            let row = base.advanced(by: CVPixelBufferGetBytesPerRow(source) * y)
            memset(row, 0, width * 2)
            memset(row.advanced(by: width * 2), 255, width * 2)
        }
        return source
    }

    @Test func returnFrameIsBoundedAndIndependentOfThePlayerSurface() throws {
        let source = try pixelBuffer(width: 3840, height: 2160)
        let frame = try #require(VideoDisplayState.transitionImage(source, transform: .identity))
        let rep = NSBitmapImageRep(cgImage: try #require(frame.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        #expect(rep.pixelsWide == 1920)
        #expect(rep.pixelsHigh == 1080)
        #expect(frame.size == CGSize(width: 1920, height: 1080))
        CVPixelBufferLockBaseAddress(source, [])
        defer { CVPixelBufferUnlockBaseAddress(source, []) }
        let base = try #require(CVPixelBufferGetBaseAddress(source))
        memset(base, 0, CVPixelBufferGetBytesPerRow(source) * CVPixelBufferGetHeight(source))
        #expect(rep.colorAt(x: 1800, y: 540)?.alphaComponent == 1)
    }

    @Test func portraitReturnFrameKeepsRotationWithoutUpscaling() throws {
        let source = try pixelBuffer(width: 32, height: 16)
        let rotation = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 16, ty: 0)
        let frame = try #require(VideoDisplayState.transitionImage(source, transform: rotation))
        #expect(frame.size == CGSize(width: 16, height: 32))
        let bitmap = NSBitmapImageRep(cgImage: try #require(frame.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        #expect(bitmap.pixelsWide == 16)
        #expect(bitmap.pixelsHigh == 32)
        let top = try #require(bitmap.colorAt(x: 8, y: 4)?.usingColorSpace(.sRGB))
        let bottom = try #require(bitmap.colorAt(x: 8, y: 28)?.usingColorSpace(.sRGB))
        #expect(top.redComponent < 0.01)
        #expect(bottom.redComponent > 0.99)
    }

    @Test func timelineCadenceScalesWithDuration() {
        #expect(MediaPlaybackTime.clockInterval(duration: 4) == 1.0 / 30)
        #expect(MediaPlaybackTime.clockInterval(duration: 90) == 0.1)
        #expect(MediaPlaybackTime.clockInterval(duration: 1200) == 0.2)
    }

    @Test func soundFollowsWindowWithoutSharingPlayers() {
        let settings = PlaybackSoundSettings()
        let first = MediaPlaybackSession()
        first.useSoundSettings(settings)
        first.volume = 0.35
        first.toggleMute()
        first.stop()
        let second = MediaPlaybackSession()
        second.useSoundSettings(settings)
        #expect(second.player.volume == Float(0.35))
        #expect(second.player.isMuted)
        second.volume = 0
        second.toggleMute()
        let third = MediaPlaybackSession()
        third.useSoundSettings(settings)
        #expect(third.player.volume == 0)
        #expect(!third.player.isMuted)
        let otherWindow = MediaPlaybackSession()
        otherWindow.useSoundSettings(PlaybackSoundSettings())
        #expect(otherWindow.player.volume == 1)
        #expect(!otherWindow.player.isMuted)
    }

    @Test func videoShortcutBoundariesAndRepeat() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url, requiresVideo: true) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        #expect(!session.handleMediaShortcut("i", repeated: false))
        for _ in 0..<10 { _ = session.handleMediaShortcut("]", repeated: true) }
        #expect(session.playbackRate == 2)
        for _ in 0..<10 { _ = session.handleMediaShortcut("[", repeated: true) }
        #expect(session.playbackRate == 0.5)
        #expect(session.handleMediaShortcut("\\", repeated: false))
        #expect(session.playbackRate == 1)
        #expect(session.handleMediaShortcut("m", repeated: true))
        #expect(!session.isMuted)
        #expect(session.handleMediaShortcut("k", repeated: true))
        #expect(session.handleMediaShortcut(" ", repeated: true))
        #expect(!session.isPlaying)
    }

    @Test func realScreenRecordingLoadsAndSeeks() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.viewerRecording)
        let start = ContinuousClock.now
        let cover = await VideoThumbnailGenerator.image(at: url, maxPixelSize: 512)
        let covered = ContinuousClock.now
        #expect(cover?.size.width == 512)
        let task = Task { await session.loadAndMonitor(url: url, requiresVideo: true) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        let loaded = ContinuousClock.now
        #expect(session.fileInfo?.size == CGSize(width: 2892, height: 1818))
        var timings: [Duration] = []
        for seconds in [2.75, 0.25, 1.5, 3.0, 0.5] {
            let before = ContinuousClock.now
            session.editPosition(true)
            session.updatePreview(seconds)
            session.editPosition(false)
            for _ in 0..<200 {
                if !session.isSeeking { break }
                try await Task.sleep(for: .milliseconds(5))
            }
            timings.append(before.duration(to: .now))
            #expect(!session.isSeeking && !session.seekInterrupted)
            #expect(abs(session.player.currentTime().seconds - seconds) < 0.01)
        }
        print("Video recording cover=\(start.duration(to: covered)) ready=\(covered.duration(to: loaded)) seeks=\(timings)")
        #expect(!session.isPlaying)
    }

    @Test func speedPreservesPauseAndAppliesToPlaybackOnlyInThisSession() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        session.setPlaybackRate(1.5)
        #expect(session.player.rate == 0)
        #expect(session.player.defaultRate == 1.5)
        session.togglePlayback()
        #expect(session.player.rate == 1.5)
        session.setPlaybackRate(0.75)
        #expect(session.player.rate == 0.75)
        session.setPlaybackRate(0)
        #expect(session.playbackRate == 0.75)
        session.stop()
        #expect(session.player.defaultRate == 1)
        #expect(session.playbackRate == 1)
    }

    @Test func retryConsumesOnlyTheCurrentPlaybackFailure() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        #expect(!session.beginRetry())
        let item = try #require(session.player.currentItem)
        session.handleFailure(item)
        #expect(session.beginRetry())
        #expect(!session.beginRetry())
        session.handleFailure(item)
        #expect(session.phase == .loading)
    }

    @Test func videoScrubChasesLatestFrameAndCommitsPrecisely() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        session.editPosition(true)
        for time in [0.1, 0.3, 0.05, 0.25] {
            session.updatePreview(time)
            session.previewScrub(video: true)
        }
        for _ in 0..<100 {
            if abs(session.player.currentTime().seconds - 0.25) < 0.04 { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(session.isScrubbing)
        #expect(abs(session.player.currentTime().seconds - 0.25) < 0.04)
        #expect(session.player.rate == 0)
        session.updatePreview(0.125)
        session.editPosition(false)
        for _ in 0..<100 {
            if abs(session.player.currentTime().seconds - 0.125) < 0.002 { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(!session.isScrubbing)
        #expect(abs(session.player.currentTime().seconds - 0.125) < 0.002)
        #expect(!session.isPlaying)
    }

    @Test func scrubbingTemporarilyPausesAndResumesAtSelectedSpeed() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        session.setPlaybackRate(0.5)
        session.togglePlayback()
        session.editPosition(true)
        session.updatePreview(0.1)
        session.previewScrub(video: true)
        #expect(session.player.rate == 0)
        #expect(session.isPlaying)
        session.editPosition(false)
        for _ in 0..<100 {
            if session.player.rate > 0 { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(session.player.rate == 0.5)
    }

    @Test func switchingDuringScrubDiscardsTheOldEdit() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        let original = try #require(session.player.currentItem)
        let bounds = try #require(session.seekWindow.bounds)
        session.editPosition(true)
        session.updatePreview(bounds.upperBound)
        session.previewScrub(video: true)
        #expect(session.time == bounds.upperBound)
        session.stop()
        #expect(session.player.currentItem == nil)
        let replacement = Task { await session.loadAndMonitor(url: url) }
        defer { replacement.cancel() }
        try await waitUntilReady(session)
        session.editPosition(false)
        session.handleFailure(original)
        #expect(session.player.currentItem !== original)
        #expect(session.phase == .ready)
        #expect(session.time == 0)
        #expect(!session.isPlaying)
        #expect(!session.seekInterrupted)
    }

    @Test func bufferingCanBePausedAndCannotLeakIntoNextSelection() async throws {
        let session = MediaPlaybackSession()
        let url = try #require(TestPaths.tinyVideo)
        let task = Task { await session.loadAndMonitor(url: url) }
        defer { task.cancel(); session.stop() }
        try await waitUntilReady(session)
        let original = try #require(session.player.currentItem)
        session.updateActivity(for: original, status: .waitingToPlayAtSpecifiedRate, rate: 0)
        #expect(session.isPlaying && session.isWaitingForPlayback)
        session.togglePlayback()
        #expect(!session.isPlaying && !session.isWaitingForPlayback)
        session.updateActivity(for: original, status: .waitingToPlayAtSpecifiedRate, rate: 0)
        session.stop()
        #expect(session.player.currentItem == nil)
        let replacement = Task { await session.loadAndMonitor(url: url) }
        defer { replacement.cancel() }
        try await waitUntilReady(session)
        session.updateActivity(for: original, status: .waitingToPlayAtSpecifiedRate, rate: 0)
        #expect(!session.isWaitingForPlayback && !session.isPlaying)
        session.volume = 0.35
        #expect(session.player.volume == 0.35)
        session.toggleMute()
        #expect(session.player.isMuted)
        session.toggleMute()
        #expect(!session.player.isMuted)
        #expect(session.player.volume == 0.35)
    }

    private func waitUntilReady(_ session: MediaPlaybackSession) async throws {
        for _ in 0..<100 {
            if session.phase == .ready && session.seekWindow.bounds != nil { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        try #require(session.phase == .ready && session.seekWindow.bounds != nil)
    }
}
