//
//  ToastSink.swift
//  ImageGallery
//
//  Shared presentation-feedback boundary used by submodels.
//

/// A main-actor feedback endpoint that keeps submodels independent from the
/// window's concrete toast queue implementation.
struct ToastSink {
    typealias Handler = @MainActor (
        String,
        ToastView.ToastType,
        ToastInfo.Duration,
        (() -> Void)?
    ) -> Void

    private let handler: Handler

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    func callAsFunction(
        _ message: String,
        _ type: ToastView.ToastType,
        _ duration: ToastInfo.Duration,
        _ undoAction: (() -> Void)?
    ) {
        handler(message, type, duration, undoAction)
    }

    static let disconnected = ToastSink { _, _, _, _ in }
}
