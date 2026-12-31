//
//  GridSpeechAnnouncer.swift
//  ImageGallery
//
//  Speaks the current selection through AVSpeechSynthesizer. The synthesizer
//  instance is reused across requests so an earlier utterance is stopped
//  instead of overlapping the next one.
//

import AVFoundation
import Foundation

@MainActor
final class GridSpeechAnnouncer {
    private let synthesizer = AVSpeechSynthesizer()

    func announce(_ photos: [Photo]) {
        let message = photos.count == 1
            ? Copy.Feedback.speakOnePhoto(photos[0].filename)
            : Copy.Feedback.speakMultiplePhotos(photos.count, firstFilename: photos[0].filename)
        let utterance = AVSpeechUtterance(string: message)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier ?? "en-US")
            ?? AVSpeechSynthesisVoice()
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(utterance)
    }
}
