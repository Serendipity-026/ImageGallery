//
//  GridViewModel+MediaInteractions.swift
//  ImageGallery
//

import Foundation

extension GridViewModel {
    func speakSelection() {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else {
            dependencies.actions.enqueueToast(Copy.Library.toastSelectSpeakFirst, .info, .normal, nil)
            return
        }
        speechAnnouncer.announce(photos)
    }
}
