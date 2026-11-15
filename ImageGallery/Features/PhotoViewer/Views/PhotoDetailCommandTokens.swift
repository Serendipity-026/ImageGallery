//
//  PhotoDetailCommandTokens.swift
//  ImageGallery
//
//  Explicit command tokens for parent toolbar actions consumed by PhotoDetailView.
//

import Foundation

// swift6-mode-scan: ignore sendable_struct_missing Sendable 标注已加 (Int value fields, compiler-derived true Sendable)
struct PhotoDetailCommandTokens: Equatable, Sendable {
    var favorite = 0
    var rating = 0
    var ratingValue = 0
    var revealInFinder = 0
    var zoomIn = 0
    var zoomOut = 0
    var resetZoom = 0
    var actualSize = 0
    var toggleInspector = 0
    var openInspector = 0
    var openBatchInspector = 0
    var toggleSlideshow = 0
    var toggleFilmstrip = 0
    var dismiss = 0
}
