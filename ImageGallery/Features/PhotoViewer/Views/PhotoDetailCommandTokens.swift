//
//  PhotoDetailCommandTokens.swift
//  ImageGallery
//
//  Explicit command tokens for parent toolbar actions consumed by PhotoDetailView.
//

import Foundation

// swift6-mode-scan: ignore sendable_struct_missing V6.460.1 Sendable 标注已加 (7 个 Int value, 编译器自动 derive 真 Sendable, 非 escape hatch)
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
    var dismiss = 0
}
