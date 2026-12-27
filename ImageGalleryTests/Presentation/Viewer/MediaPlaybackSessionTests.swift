import AVFoundation
import Testing
@testable import ImageGallery

@MainActor
struct MediaPlaybackSessionTests {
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
