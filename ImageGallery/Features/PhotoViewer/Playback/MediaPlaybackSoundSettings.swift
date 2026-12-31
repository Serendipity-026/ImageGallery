//
//  MediaPlaybackSoundSettings.swift
//  ImageGallery
//
//  Window-local listening preferences and the session's volume/mute bridge.
//

import AVFoundation
import Observation

/// Window-local listening preferences. Playback position and speed belong to the item.
@MainActor @Observable
final class PlaybackSoundSettings {
    var volume = 1.0
    var isMuted = false
}

extension MediaPlaybackSession {
    var volume: Double {
        get { sound.volume }
        set {
            sound.volume = newValue
            player.volume = Float(newValue)
        }
    }
    var isMuted: Bool { sound.isMuted }

    func useSoundSettings(_ settings: PlaybackSoundSettings) {
        sound = settings
        player.volume = Float(settings.volume)
        player.isMuted = settings.isMuted
    }
}
