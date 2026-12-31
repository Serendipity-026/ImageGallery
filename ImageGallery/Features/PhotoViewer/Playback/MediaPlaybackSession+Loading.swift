//
//  MediaPlaybackSession+Loading.swift
//  ImageGallery
//
//  Asset preparation and the readiness/seekability monitor loop for one
//  playback session. Transport controls stay on the session itself; these
//  helpers keep the cancellation, generation and failure guards together.
//

import AVFoundation

extension MediaPlaybackSession {
    /// Loads asset metadata and installs the file monitors. Returns false when
    /// the load was superseded, cancelled, or already failed; failures move
    /// the session to `.failed` before returning.
    func prepareAsset(
        _ asset: AVURLAsset,
        url: URL,
        requiresVideo: Bool,
        generation: Int
    ) async throws -> Bool {
        #if DEBUG
        if let delay = AppRuntimeEnvironment.uiTestMediaLoadDelay() {
            try await Task.sleep(for: delay)
        }
        #endif
        guard !Task.isCancelled, sessionGeneration == generation else { return false }
        guard try installFileMonitors(for: url, generation: generation) else {
            failPlayback()
            return false
        }
        let playable = try await asset.load(.isPlayable)
        guard !Task.isCancelled, sessionGeneration == generation else { return false }
        guard playable else {
            failPlayback()
            return false
        }
        if requiresVideo {
            guard try await prepareVideoTrack(asset, generation: generation) else { return false }
        }
        return true
    }

    /// Selects the first decodable video track and records its preferred
    /// transform. Returns false when no usable track exists or the load
    /// stopped being current.
    private func prepareVideoTrack(_ asset: AVURLAsset, generation: Int) async throws -> Bool {
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard !Task.isCancelled, sessionGeneration == generation else { return false }
        var supportedTrack: AVAssetTrack?
        for track in tracks {
            let decodable = try await track.load(.isDecodable)
            guard !Task.isCancelled, sessionGeneration == generation else { return false }
            if decodable { supportedTrack = track; break }
        }
        guard let supportedTrack else { failPlayback(); return false }
        let transform = try? await supportedTrack.load(.preferredTransform)
        guard !Task.isCancelled, sessionGeneration == generation else { return false }
        videoTransform = transform ?? .identity
        return true
    }

    /// Polls item readiness and seekability independently of the playback
    /// clock until the task is cancelled, the session changes generation, or
    /// the item settles into a final failure.
    func monitorPlayback(item: AVPlayerItem, url: URL, generation: Int) async throws {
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
                updateReadyState(for: item, url: url)
                if clockObserver == nil, duration > 0 {
                    clockObserver = installClockObserver(generation: generation)
                }
                if clockObserver == nil || player.timeControlStatus != .playing { syncPlaybackTime() }
                updateActivity(for: item, status: player.timeControlStatus, rate: player.rate)
            }
            let interval = pollInterval(installed: installed)
            try await Task.sleep(for: .milliseconds(interval))
        }
    }

    private func updateReadyState(for item: AVPlayerItem, url: URL) {
        phase = .ready
        duration = MediaPlaybackTime.knownDuration(item.duration.seconds) ?? 0
        // The inspector needs stable attributes, never the playback clock.
        let info = PlaybackFileInfo(url: url, duration: duration, size: item.presentationSize)
        if info != fileInfo { fileInfo = info }
        let window = currentWindow(item)
        if seekWindow != window { seekWindow = window }
    }

    private func installClockObserver(generation: Int) -> Any? {
        let seconds = MediaPlaybackTime.clockInterval(duration: duration)
        let interval = CMTime(seconds: seconds, preferredTimescale: 600)
        return player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.sessionGeneration == generation, self.phase == .ready else { return }
                self.syncPlaybackTime()
            }
        }
    }

    private func pollInterval(installed: ContinuousClock.Instant) -> Int {
        // Check readiness and seekability independently of the playback clock.
        if phase == .loading && installed.duration(to: .now) < .seconds(1) {
            return 40
        } else if phase == .ready && !isPlaying && !isSeeking {
            return 400
        } else {
            return 200
        }
    }

    // The caller tears down both monitors via failPlayback on false or error.
    func installFileMonitors(for url: URL, generation: Int) throws -> Bool {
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
}
