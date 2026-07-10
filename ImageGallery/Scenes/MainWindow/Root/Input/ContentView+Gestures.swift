//
//  ContentView+Gestures.swift
//  ImageGallery
//
//  ContentView gesture handlers shared by the main window grid.
//

import SwiftUI

extension ContentView {
    func handlePhotoDoubleTap(_ photo: Photo) {
        model.grid.enterImmersive(photo)
    }
}
