//
//  GalleryErrorSink.swift
//  ImageGallery
//
//  Shared error-presentation boundary used by submodels.
//

/// A main-actor error endpoint that keeps submodels independent from the
/// window's concrete error presentation and recovery implementation.
struct GalleryErrorSink {
    typealias Handler = @MainActor (GalleryError) -> Void

    private let handler: Handler

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    func callAsFunction(_ error: GalleryError) {
        handler(error)
    }

    static let disconnected = GalleryErrorSink { _ in }
}
