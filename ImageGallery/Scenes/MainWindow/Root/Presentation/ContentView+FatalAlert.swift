//
//  ContentView+FatalAlert.swift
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
            Copy.fatalErrorTitle,
            isPresented: isPresented,
            presenting: model.fatalErrorBinding
        ) { binding in
            switch binding.recovery {
            case .retry(let action):
                Button(Copy.storageRetry) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .undo(let action):
                Button(Copy.undo) {
                    action()
                    model.dismissFatalError()
                }
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            case .dismiss, .contactSupport, .none:
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            @unknown default:
                Button(Copy.ok, role: .cancel) {
                    model.dismissFatalError()
                }
            }
        } message: { binding in
            if case .contactSupport = binding.recovery {
                Text("\(binding.message)\n\n\(Copy.fatalContactSupportHint)")
            } else {
                Text(binding.message)
            }
        }
    }
}
