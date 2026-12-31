//
//  GridViewModel+MediaInteractions.swift
//  ImageGallery
//

import Foundation

extension GridViewModel {
    func speakSelection() {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else {
            dependencies.actions.enqueueToast(Copy.toastSelectSpeakFirst, .info, .normal, nil)
            return
        }
        speechAnnouncer.announce(photos)
    }
}
