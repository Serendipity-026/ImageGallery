//
//  MediaPlaybackSupport.swift
//  ImageGallery
//
//  Pure helpers for media playback: failure routing, file signatures, activity
//  and clock formatting used by MediaPlaybackSession and its views.
//

import AVFoundation
import Foundation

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
    // Roughly one point per tick on a 900 pt track, bounded for very short and long files.
    static func clockInterval(duration: Double) -> Double {
        min(0.2, max(1.0 / 30, duration / 900))
    }

    // AAC priming and container timescales may put a nominal whole second
    // just below its boundary. Keep seek bounds exact and correct display only.
    private static func totalSeconds(_ duration: Double) -> Int? {
        guard let duration = knownDuration(duration) else { return nil }
        let whole = duration.rounded(.up)
        return Int(exactly: whole - duration < 0.05 ? whole : duration.rounded(.down))
    }

    /// Reserve the same hour field on both sides from the first frame.
    static func label(position: Double, duration: Double) -> String {
        let elapsed = previewLabel(position, duration: duration)
        return "\(elapsed) / \(durationLabel(duration) ?? "--:--")"
    }

    static func previewLabel(_ time: Double, duration: Double) -> String {
        let current = elapsedPosition(time, duration: duration)
        let total = totalSeconds(duration)
        let seconds = (current == duration ? total : Int(exactly: current.rounded(.down))) ?? 0
        return clock(seconds, hours: (total ?? seconds) / 3600)
    }

    static func durationLabel(_ duration: Double) -> String? {
        guard let seconds = totalSeconds(duration) else { return nil }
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
