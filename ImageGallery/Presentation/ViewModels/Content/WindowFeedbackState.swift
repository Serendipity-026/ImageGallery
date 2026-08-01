//
//  WindowFeedbackState.swift
//  ImageGallery
//

import Foundation
import Observation

/// Window-scoped presentation feedback. Keeping these values together prevents
/// transient UI feedback from leaking into library-health state.
@MainActor
@Observable
final class WindowFeedbackState {
    var toastQueue: [ToastInfo] = []
    var storageErrorMessage: String?
    var fatalErrorBinding: FatalErrorBinding?
}
