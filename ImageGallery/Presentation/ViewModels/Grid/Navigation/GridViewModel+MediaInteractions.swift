//
//  GridViewModel+MediaInteractions.swift
//  ImageGallery
//

import AVFoundation

extension GridViewModel {
    func speakSelection() {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else {
            dependencies.actions.enqueueToast(Copy.toastSelectSpeakFirst, .info, .normal, nil)
            return
        }
        let message = photos.count == 1
            ? Copy.speakOnePhoto(photos[0].filename)
            : Copy.speakMultiplePhotos(photos.count, firstFilename: photos[0].filename)
        let utterance = AVSpeechUtterance(string: message)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier ?? "en-US")
            ?? AVSpeechSynthesisVoice()
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        speechSynthesizer.stopSpeaking(at: .immediate)
        speechSynthesizer.speak(utterance)
    }
}
