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
    var volume: Double = 1 {
        didSet { player.volume = Float(volume) }
    }
    private(set) var isPlaying = false
    private(set) var isWaitingForPlayback = false
    private(set) var isMuted = false
    private(set) var seekWindow = PlaybackSeekWindow()
    private(set) var seekInterrupted = false
    @ObservationIgnored private var isSeeking = false
    @ObservationIgnored private var seekGeneration = 0
    @ObservationIgnored private var sessionGeneration = 0
    @ObservationIgnored private var availabilityMonitor: PhotoLibraryFileMonitor?
    @ObservationIgnored private var contentMonitor: PhotoLibraryFileMonitor?

    func updatePreview(_ seconds: Double) {
        guard isSeeking, let target = seekWindow.target(seconds) else { return }
        time = target
    }

    func editPosition(_ editing: Bool) {
        guard phase == .ready else { return }
        if editing {
            seekGeneration &+= 1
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

    func loadAndMonitor(url: URL) async {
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
                    if !isSeeking {
                        let position = player.currentTime().seconds
                        time = MediaPlaybackTime.elapsedPosition(position, duration: duration)
                    }
                    updateActivity(for: item, status: player.timeControlStatus, rate: player.rate)
                }
                try await Task.sleep(for: .milliseconds(200))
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

    func updateActivity(for item: AVPlayerItem, status: AVPlayer.TimeControlStatus, rate: Float) {
        guard phase == .ready, player.currentItem === item else { return }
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
    }

    private func failPlayback() {
        stop()
        phase = .failed
    }

    func stop() {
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
        seekWindow = PlaybackSeekWindow()
        seekInterrupted = false
        player.currentItem?.cancelPendingSeeks()
        player.pause()
        player.replaceCurrentItem(with: nil)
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

    func togglePlayback() {
        guard phase == .ready else { return }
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
        isMuted.toggle()
        player.isMuted = isMuted
    }
}

nonisolated enum PlaybackFailureRouting {
    static func matchesCurrentItem(_ object: Any?, currentItem: AVPlayerItem?) -> Bool {
        guard let item = object as? AVPlayerItem, let currentItem else { return false }
        return item === currentItem
    }
}

/// File identity catches atomic replacement even if size and timestamp match;
/// unrelated attribute notifications do not interrupt the current session.
nonisolated struct MediaPlaybackFileSignature: Equatable, Sendable {
    let size: UInt64
    let modified: Date
    let device: UInt64
    let inode: UInt64

    static func read(_ url: URL) -> Self? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber,
              let modified = attrs[.modificationDate] as? Date,
              let device = attrs[.systemNumber] as? NSNumber,
              let inode = attrs[.systemFileNumber] as? NSNumber else { return nil }
        return Self(size: size.uint64Value, modified: modified, device: device.uint64Value, inode: inode.uint64Value)
    }
}

/// A waiting player still has an active play request; pressing Pause must
/// cancel it even when AVPlayer temporarily reports a zero playback rate.
nonisolated enum MediaPlaybackActivity {
    static func shouldPause(status: AVPlayer.TimeControlStatus, rate: Float) -> Bool {
        status == .playing || status == .waitingToPlayAtSpecifiedRate || rate != 0
    }
}

/// Presentation dimensions account for video orientation. Ignore missing,
/// fractional sub-pixel and non-finite sizes instead of inventing a ratio.
nonisolated struct PlaybackFileInfo: Equatable, Sendable {
    let url: URL
    let duration: Double
    let size: CGSize

    var dimensions: (width: Int, height: Int)? {
        guard let width = Int(exactly: size.width.rounded()),
              let height = Int(exactly: size.height.rounded()),
              width > 0, height > 0 else { return nil }
        return (width, height)
    }
}

/// Keep elapsed time meaningful even when a stream has no known duration;
/// the disabled slider still needs a value within its temporary range.
nonisolated enum MediaPlaybackTime {
    /// Reserve the same hour field on both sides from the first frame.
    static func label(position: Double, duration: Double) -> String {
        func wholeSeconds(_ value: Double) -> Int? {
            Int(exactly: value.rounded(.down))
        }

        let total = knownDuration(duration).flatMap(wholeSeconds)
        let elapsed = wholeSeconds(elapsedPosition(position, duration: duration)) ?? 0
        let hours = (total ?? elapsed) / 3600
        return "\(clock(elapsed, hours: hours)) / \(total.map { clock($0, hours: hours) } ?? "--:--")"
    }

    static func durationLabel(_ duration: Double) -> String? {
        guard let valid = knownDuration(duration), let seconds = Int(exactly: valid.rounded(.down)) else { return nil }
        return clock(seconds, hours: seconds / 3600)
    }

    private static func clock(_ seconds: Int, hours: Int) -> String {
        let minutesAndSeconds = String(format: "%02d:%02d", seconds / 60 % 60, seconds % 60)
        guard hours > 0 else { return minutesAndSeconds }
        let hour = String(seconds / 3600)
        return String(repeating: "0", count: max(0, String(hours).count - hour.count)) + hour + ":" + minutesAndSeconds
    }

    static func knownDuration(_ seconds: Double) -> Double? {
        seconds.isFinite && seconds > 0 ? seconds : nil
    }

    static func elapsedPosition(_ position: Double, duration: Double) -> Double {
        guard position.isFinite else { return 0 }
        let elapsed = max(0, position)
        return min(elapsed, knownDuration(duration) ?? elapsed)
    }

    static func sliderPosition(_ position: Double, duration: Double) -> Double {
        let upperBound = knownDuration(duration) ?? 0.001
        return min(elapsedPosition(position, duration: duration), upperBound)
    }
}
