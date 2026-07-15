//
//  PhotoViewerImageRequest.swift
//  ImageGallery
//

import CoreGraphics

enum PhotoViewerImageRequest {
    /// Browsing is deliberately preview-first: 2048 px keeps a normal macOS
    /// window sharp without decoding a camera original into memory.
    static let maxPixelSize: CGFloat = 2_048
}
