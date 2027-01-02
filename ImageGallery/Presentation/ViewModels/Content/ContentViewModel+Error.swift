//
//  ContentViewModel+Error.swift
//  ImageGallery
//
//  Central AppError presentation and fatal alert state.
//

import Foundation
import os  // Logger

extension ContentViewModel {
    /// Presents an AppError through the channel implied by its severity:
    ///   - .transient → enqueueToast (auto-dismiss 5s, undoAction nil)
    ///   - .persistent → storageErrorMessage = userMessage (banner retry/dismiss)
    ///   - .fatal → fatalErrorBinding = (message: userMessage, recovery: error.recovery)
    ///   - Any severity -> Logger.app.error logs technicalDetail (including Error.description)
    func present(_ error: AppError) {
        Logger.app.error("AppError present: \(error.technicalDetail ?? error.userMessage, privacy: .private)")

        switch error.severity {
        case .transient:
            let undoAction: (() -> Void)? = {
                if case .undo(let action) = error.recovery { return action }
                return nil
            }()
            enqueueToast(
                error.userMessage,
                type: .error,
                duration: .long,
                undoAction: undoAction
            )

        case .persistent:
            storageErrorMessage = error.userMessage

        case .fatal:
            // Fatal severity is presented by the main window alert modifier.
            self.fatalErrorBinding = FatalErrorBinding(
                message: error.userMessage,
                recovery: error.recovery
            )
        @unknown default: break
        }
    }

    /// Fatal alert state consumed by the main window alert modifier.
    /// Kept as a wrapper because the stored property is observation-ignored.
    var fatalErrorBinding: FatalErrorBinding? {
        get { _fatalErrorBinding }
        set { _fatalErrorBinding = newValue }
    }

    /// Dismisses the currently presented fatal error alert while keeping its message.
    func dismissFatalError() {
        guard _fatalErrorBinding != nil else { return }
        _fatalErrorBinding?.isPresented = false
    }
}

/// Fatal error alert data for the main window.
// swift6-mode-scan: ignore unchecked_sendable_misuse ErrorRecovery holds a () -> Void closure, which Swift 6 mode does not treat as Sendable by default; uses @unchecked as an escape hatch
// Sync discipline: UI alert state confined to the @MainActor ContentViewModel; recovery closure follows its main-actor isolation.
struct FatalErrorBinding: Equatable, @unchecked Sendable {
    let message: String
    let recovery: ErrorRecovery?

    var isPresented: Bool = true
}
