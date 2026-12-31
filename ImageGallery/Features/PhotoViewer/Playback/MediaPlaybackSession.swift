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
    private(set) var phase: Phase = .loading
    private(set) var time: Double = 0
    private(set) var duration: Double = 0
    private(set) var fileInfo: PlaybackFileInfo?
    var sound = PlaybackSoundSettings()
    private(set) var isPlaying = false
    private(set) var isWaitingForPlayback = false
    private(set) var seekWindow = PlaybackSeekWindow()
    private(set) var seekInterrupted = false
    private(set) var isScrubbing = false
    @ObservationIgnored private var resumeAfterScrub: Bool?
    @ObservationIgnored private var previewInFlight = false
    @ObservationIgnored private(set) var isSeeking = false
    @ObservationIgnored private var seekGeneration = 0
    @ObservationIgnored private var sessionGeneration = 0
    @ObservationIgnored private var availabilityMonitor: PhotoLibraryFileMonitor?
    @ObservationIgnored private var contentMonitor: PhotoLibraryFileMonitor?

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

    @ObservationIgnored private(set) var videoTransform = CGAffineTransform.identity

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
            #if DEBUG
            if let delay = AppRuntimeEnvironment.uiTestMediaLoadDelay() {
                try await Task.sleep(for: delay)
            }
            #endif
            guard !Task.isCancelled, sessionGeneration == generation else { return }
            guard try installFileMonitors(for: url, generation: generation) else {
                failPlayback()
                return
            }
            let playable = try await asset.load(.isPlayable)
            guard !Task.isCancelled, sessionGeneration == generation else { return }
            guard playable else {
                failPlayback()
                return
            }
            if requiresVideo {
                let tracks = try await asset.loadTracks(withMediaType: .video)
                guard !Task.isCancelled, sessionGeneration == generation else { return }
                var supportedTrack: AVAssetTrack?
                for track in tracks {
                    let decodable = try await track.load(.isDecodable)
                    guard !Task.isCancelled, sessionGeneration == generation else { return }
                    if decodable { supportedTrack = track; break }
                }
                guard let supportedTrack else { failPlayback(); return }
                let transform = try? await supportedTrack.load(.preferredTransform)
                guard !Task.isCancelled, sessionGeneration == generation else { return }
                videoTransform = transform ?? .identity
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
            var clockObserver: Any?
            defer {
                if let clockObserver {
                    PerformanceMetricsRecorder.shared.sampleGridMemory("clockRemovalStart")
                    player.removeTimeObserver(clockObserver)
                    PerformanceMetricsRecorder.shared.sampleGridMemory("clockRemovalEnd")
                }
            }
            let installed = ContinuousClock.now
            while !Task.isCancelled, sessionGeneration == generation {
                if phase == .failed { return }
                if item.status == .failed {
                    failPlayback()
                    return
                }
                if item.status == .readyToPlay {
                    phase = .ready
                    duration = MediaPlaybackTime.knownDuration(item.duration.seconds) ?? 0
                    // The inspector needs stable attributes, never the playback clock.
                    let info = PlaybackFileInfo(url: url, duration: duration, size: item.presentationSize)
                    if info != fileInfo { fileInfo = info }
                    let window = currentWindow(item)
                    if seekWindow != window { seekWindow = window }
                    if clockObserver == nil, duration > 0 {
                        let seconds = MediaPlaybackTime.clockInterval(duration: duration)
                        let interval = CMTime(seconds: seconds, preferredTimescale: 600)
                        clockObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
                            MainActor.assumeIsolated {
                                guard let self, self.sessionGeneration == generation, self.phase == .ready else { return }
                                self.syncPlaybackTime()
                            }
                        }
                    }
                    if clockObserver == nil || player.timeControlStatus != .playing { syncPlaybackTime() }
                    updateActivity(for: item, status: player.timeControlStatus, rate: player.rate)
                }
                // Check readiness and seekability independently of the playback clock.
                let interval: Int
                if phase == .loading && installed.duration(to: .now) < .seconds(1) {
                    interval = 40
                } else if phase == .ready && !isPlaying && !isSeeking {
                    interval = 400
                } else {
                    interval = 200
                }
                try await Task.sleep(for: .milliseconds(interval))
            }
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled, sessionGeneration == generation { failPlayback() }
        }
    }

    // The caller tears down both monitors via failPlayback on false or error.
    private func installFileMonitors(for url: URL, generation: Int) throws -> Bool {
        // AVPlayer can keep decoding an unlinked file via an open handle.
        // Observe the containing directory so disappearance of the owned
        // path stops this session rather than silently continuing playback.
        let monitor = PhotoLibraryFileMonitor()
        try monitor.start(directory: url.deletingLastPathComponent()) { [weak self] in
            guard !FileManager.default.isReadableFile(atPath: url.path) else { return }
            Task { @MainActor [weak self] in
                guard let self, sessionGeneration == generation,
                      !FileManager.default.isReadableFile(atPath: url.path) else { return }
                failPlayback()
            }
        }
        availabilityMonitor = monitor
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            return false
        }
        // A readable path may still have been truncated or overwritten in
        // place. Stop the old session instead of playing cached stale data.
        let initialSignature = MediaPlaybackFileSignature.read(url)
        let fileMonitor = PhotoLibraryFileMonitor()
        try fileMonitor.start(file: url) { [weak self] in
            guard MediaPlaybackFileSignature.read(url) != initialSignature else { return }
            Task { @MainActor [weak self] in
                guard let self, sessionGeneration == generation,
                      MediaPlaybackFileSignature.read(url) != initialSignature else { return }
                failPlayback()
            }
        }
        contentMonitor = fileMonitor
        guard MediaPlaybackFileSignature.read(url) == initialSignature else {
            return false
        }
        return true
    }

    private func syncPlaybackTime() {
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

    private func currentWindow(_ item: AVPlayerItem) -> PlaybackSeekWindow {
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

    private func failPlayback() {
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
