//
//  MainWindowFatalAlert.swift
//  ImageGallery
//
//  Fatal error alert presentation for the main window shell.
//

import SwiftUI

extension View {
    @MainActor
    func fatalErrorAlert(model: ContentViewModel) -> some View {
        let isPresented = Binding<Bool>(
            get: { model.fatalErrorBinding?.isPresented ?? false },
            set: { newValue in
                if !newValue {
                    model.dismissFatalError()
                }
            }
        )
        return self.alert(
            Copy.Feedback.fatalErrorTitle,
            isPresented: isPresented,
            presenting: model.fatalErrorBinding
        ) { binding in
            switch binding.recovery {
            case .retry(let action):
                Button(Copy.Feedback.storageRetry) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.Feedback.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .undo(let action):
                Button(Copy.Navigation.undo) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.Feedback.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .dismiss, .contactSupport, .none:
                Button(Copy.Feedback.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            @unknown default:
                Button(Copy.Feedback.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            }
        } message: { binding in
            if case .contactSupport = binding.recovery {
                Text("\(binding.message)\n\n\(Copy.Feedback.fatalContactSupportHint)")
            } else {
                Text(binding.message)
            }
        }
    }
}
