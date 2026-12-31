import AVFoundation
import Observation

/// Owns exactly one selection. Old item notifications, file events and seek
/// completions cannot act on the next selection or a retried item.
@MainActor @Observable
final class MediaPlaybackSession {
    enum Phase { case loading, ready, failed }

    let player = AVPlayer()
    #if DEBUG
    private let simulateSeekWindow = AppRuntimeEnvironment.isUITesting()
    private var interruptNextSeek = ProcessInfo.processInfo.arguments.contains("-uitest-partial-seek-range")
    #endif
    var phase: Phase = .loading
    private(set) var time: Double = 0
    var duration: Double = 0
    var fileInfo: PlaybackFileInfo?
    var sound = PlaybackSoundSettings()
    private(set) var isPlaying = false
    private(set) var isWaitingForPlayback = false
    var seekWindow = PlaybackSeekWindow()
    private(set) var seekInterrupted = false
    private(set) var isScrubbing = false
    @ObservationIgnored private var resumeAfterScrub: Bool?
    @ObservationIgnored private var previewInFlight = false
    @ObservationIgnored private(set) var isSeeking = false
    @ObservationIgnored private var seekGeneration = 0
    @ObservationIgnored private(set) var sessionGeneration = 0
    @ObservationIgnored var availabilityMonitor: PhotoLibraryFileMonitor?
    @ObservationIgnored var contentMonitor: PhotoLibraryFileMonitor?

    func updatePreview(_ seconds: Double) {
        guard isSeeking, let target = seekWindow.target(seconds) else { return }
        time = target
    }

    // During a drag the player itself supplies the preview frame. Keep one
    // approximate seek in flight, then chase only the latest requested time.
    func previewScrub(video: Bool) {
        guard phase == .ready, isSeeking, !previewInFlight,
              let target = seekWindow.target(time) else { return }
        if resumeAfterScrub == nil {
            resumeAfterScrub = isPlaying || player.rate > 0 || isWaitingForPlayback
            player.pause()
        }
        isScrubbing = true
        // Audio stays silent while dragging. Commit only the final position.
        guard video else { return }
        previewInFlight = true
        let generation = seekGeneration
        let tolerance = CMTime(value: 1, timescale: 30)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: tolerance, toleranceAfter: tolerance) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, generation == seekGeneration, isScrubbing else { return }
                previewInFlight = false
                if seekWindow.target(time) != target { previewScrub(video: true) }
            }
        }
    }

    func editPosition(_ editing: Bool) {
        guard phase == .ready else { return }
        if editing {
            seekGeneration &+= 1
            previewInFlight = false
            isScrubbing = false
            isSeeking = true
        } else if isSeeking {
            seek(to: time)
        }
    }

    func handleFailure(_ object: Any?) {
        guard PlaybackFailureRouting.matchesCurrentItem(object, currentItem: player.currentItem) else { return }
        failPlayback()
    }

    /// Consume a failure synchronously, before SwiftUI launches the next task.
    func beginRetry() -> Bool {
        guard phase == .failed else { return false }
        phase = .loading
        return true
    }

    @ObservationIgnored var videoTransform = CGAffineTransform.identity

    func loadAndMonitor(url: URL, requiresVideo: Bool = false) async {
        guard !Task.isCancelled else { return }
        stop()
        phase = .loading
        time = 0
        duration = 0
        fileInfo = nil
        let generation = sessionGeneration
        defer {
            if Task.isCancelled, generation == sessionGeneration { stop() }
        }
        let asset = AVURLAsset(url: url)
        do {
            guard try await prepareAsset(asset, url: url, requiresVideo: requiresVideo, generation: generation) else {
                return
            }
            let item = AVPlayerItem(asset: asset)
            player.replaceCurrentItem(with: item)
            #if DEBUG
            if let token = AppRuntimeEnvironment.uiTestPlaybackLifecycleToken() {
                DistributedNotificationCenter.default().postNotificationName(
                    Notification.Name("ImageGallery.UITest.PlayerInstalled"), object: token,
                    userInfo: nil, deliverImmediately: true
                )
            }
            #endif
            player.volume = Float(volume)
            player.isMuted = isMuted
            try await monitorPlayback(item: item, url: url, generation: generation)
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled, sessionGeneration == generation { failPlayback() }
        }
    }

    func syncPlaybackTime() {
        // A queued tick may predate a seek. Read the live clock and never override the drag.
        guard !isSeeking else { return }
        let position = MediaPlaybackTime.elapsedPosition(player.currentTime().seconds, duration: duration)
        if time != position { time = position }
    }

    func updateActivity(for item: AVPlayerItem, status: AVPlayer.TimeControlStatus, rate: Float) {
        guard phase == .ready, resumeAfterScrub == nil, player.currentItem === item else { return }
        isWaitingForPlayback = status == .waitingToPlayAtSpecifiedRate
        isPlaying = MediaPlaybackActivity.shouldPause(status: status, rate: rate)
    }

    func currentWindow(_ item: AVPlayerItem) -> PlaybackSeekWindow {
        #if DEBUG
        if simulateSeekWindow {
            if ProcessInfo.processInfo.arguments.contains("-uitest-no-seek-range") { return PlaybackSeekWindow() }
            if ProcessInfo.processInfo.arguments.contains("-uitest-partial-seek-range") {
                let range = CMTimeRange(start: .zero, duration: CMTime(seconds: 6, preferredTimescale: 600))
                return PlaybackSeekWindow(duration: duration, ranges: [range])
            }
        }
        #endif
        return PlaybackSeekWindow(duration: duration, ranges: item.seekableTimeRanges.map(\.timeRangeValue))
    }

    private func seek(to position: Double, replay: Bool = false) {
        isScrubbing = false
        previewInFlight = false
        seekGeneration &+= 1
        let generation = seekGeneration
        guard phase == .ready, let item = player.currentItem,
              let target = currentWindow(item).target(position) else {
            finishSeek(completed: false)
            return
        }
        #if DEBUG
        if simulateSeekWindow && interruptNextSeek {
            interruptNextSeek = false
            finishSeek(completed: false)
            return
        }
        #endif
        isSeeking = true
        seekInterrupted = false
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] completed in
            Task { @MainActor [weak self] in
                guard let self, seekGeneration == generation else { return }
                finishSeek(completed: completed)
                if completed && replay { player.play() }
            }
        }
    }

    private func finishSeek(completed: Bool) {
        isSeeking = false
        seekInterrupted = !completed && phase == .ready
        time = MediaPlaybackTime.elapsedPosition(player.currentTime().seconds, duration: duration)
        if let resumeAfterScrub {
            self.resumeAfterScrub = nil
            if resumeAfterScrub && (duration <= 0 || time < duration) { player.play() }
            isPlaying = player.rate > 0
        }
    }

    func failPlayback() {
        stop()
        phase = .failed
    }

    func stop() {
        let metrics = PerformanceMetricsRecorder.shared
        metrics.sampleGridMemory("playerStopStart")
        defer { metrics.sampleGridMemory("playerStopEnd") }
        #if DEBUG
        let hadPlaybackItem = player.currentItem != nil
        if ProcessInfo.processInfo.arguments.contains("-uitest-stale-playback-failure"),
           AppRuntimeEnvironment.uiTestPlaybackLifecycleToken() != nil, let item = player.currentItem {
            PlaybackFailureTestState.previousItem = item
        }
        #endif
        phase = .loading
        sessionGeneration &+= 1
        availabilityMonitor?.stop()
        availabilityMonitor = nil
        contentMonitor?.stop()
        contentMonitor = nil
        seekGeneration &+= 1
        isSeeking = false
        isScrubbing = false
        previewInFlight = false
        resumeAfterScrub = nil
        seekWindow = PlaybackSeekWindow()
        seekInterrupted = false
        metrics.sampleGridMemory("playerMonitorsCleared")
        player.currentItem?.cancelPendingSeeks()
        player.pause()
        metrics.sampleGridMemory("playerReplaceStart")
        player.replaceCurrentItem(with: nil)
        metrics.sampleGridMemory("playerReplaceEnd")
        playbackRate = 1
        player.defaultRate = 1
        isPlaying = false
        isWaitingForPlayback = false
        #if DEBUG
        if hadPlaybackItem, let token = AppRuntimeEnvironment.uiTestPlaybackLifecycleToken() {
            DistributedNotificationCenter.default().postNotificationName(
                Notification.Name("ImageGallery.UITest.PlayerReleased"), object: token,
                userInfo: nil, deliverImmediately: true
            )
        }
        #endif
    }

    static let rates: [Float] = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]
    private(set) var playbackRate: Float = 1


    func setPlaybackRate(_ rate: Float) {
        guard phase == .ready, Self.rates.contains(rate), playbackRate != rate else { return }
        playbackRate = rate
        player.defaultRate = rate
        if player.rate > 0 { player.rate = rate }
    }

    func skip(_ seconds: Double) {
        let position = isSeeking ? time : player.currentTime().seconds
        guard phase == .ready, let target = seekWindow.target(position + seconds) else { return }
        time = target
        seek(to: target)
    }

    func togglePlayback() {
        guard phase == .ready else { return }
        if let resumeAfterScrub {
            self.resumeAfterScrub = !resumeAfterScrub
            isPlaying = !resumeAfterScrub
            return
        }
        if isWaitingForPlayback || MediaPlaybackActivity.shouldPause(status: player.timeControlStatus, rate: player.rate) {
            player.pause()
            isPlaying = false
            isWaitingForPlayback = false
        } else {
            if duration > 0 && time >= duration - 0.05 {
                seek(to: 0, replay: true)
                return
            }
            player.play()
            isPlaying = true
        }
    }

    func toggleMute() {
        sound.isMuted.toggle()
        player.isMuted = isMuted
    }
}
