//
//  MediaPlaybackSession+Shortcuts.swift
//  ImageGallery
//
//  Keyboard shortcuts for playback: skip, play/pause, mute and rate control.
//

import Foundation

extension MediaPlaybackSession {
    func handleMediaShortcut(_ key: String, repeated: Bool) -> Bool {
        guard phase == .ready, !isScrubbing else { return false }
        switch key {
        case "j": skip(-10)
        case "l": skip(10)
        case "k", " ": if !repeated { togglePlayback() }
        case "m": if !repeated { toggleMute() }
        case "[", "]":
            guard let index = Self.rates.firstIndex(of: playbackRate) else { return false }
            let next = index + (key == "[" ? -1 : 1)
            if Self.rates.indices.contains(next) { setPlaybackRate(Self.rates[next]) }
        case "\\": setPlaybackRate(1)
        default: return false
        }
        return true
    }
}
