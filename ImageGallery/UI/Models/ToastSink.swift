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
        (() -> Void)?,
        String?
    ) -> Void

    private let handler: Handler

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    func callAsFunction(
        _ message: String,
        _ type: ToastView.ToastType,
        _ duration: ToastInfo.Duration,
        _ undoAction: (() -> Void)?,
        coalescingKey: String? = nil
    ) {
        handler(message, type, duration, undoAction, coalescingKey)
    }

    static let disconnected = ToastSink { _, _, _, _, _ in }
}

/// Feedback endpoint for successful operations that have a safe next step.
/// Keeping it separate from `ToastSink` prevents a non-undo action from being
/// presented with the misleading "Undo" label.
struct ToastActionSink {
    typealias Handler = @MainActor (
        String,
        ToastView.ToastType,
        ToastInfo.Duration,
        ToastAction
    ) -> Void

    private let handler: Handler

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    func callAsFunction(
        _ message: String,
        _ type: ToastView.ToastType,
        _ duration: ToastInfo.Duration,
        _ action: ToastAction
    ) {
        handler(message, type, duration, action)
    }

    static let disconnected = ToastActionSink { _, _, _, _ in }
}
