//
//  ImmersivePhotoStackWrapper.swift
//  ImageGallery
//
//  Stable large-photo viewer host for the main-window detail column.
//

import SwiftUI

struct ImmersivePhotoStackWrapper: View {
    @Binding var immersiveBinding: UUID?
    let snapshot: [Photo]
    let configuration: PhotoDetailConfiguration
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool

    init(
        immersiveBinding: Binding<UUID?>,
        snapshot: [Photo],
        configuration: PhotoDetailConfiguration,
        commandTokens: PhotoDetailCommandTokens,
        isInspectorPresented: Binding<Bool>
    ) {
        self._immersiveBinding = immersiveBinding
        self.snapshot = snapshot
        self.configuration = configuration
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
    }

    @ViewBuilder
    var body: some View {
        if let photoID = immersiveBinding,
           snapshot.contains(where: { $0.id == photoID }) {
            PhotoDetailView(
                photos: snapshot,
                configuration: configuration,
                commandTokens: commandTokens,
                isInspectorPresented: $isInspectorPresented,
                currentIndex: Binding<Int>(
                    get: { snapshot.firstIndex(where: { $0.id == photoID }) ?? 0 },
                    set: { newValue in
                        if let newPhoto = snapshot[safe: newValue] {
                            immersiveBinding = newPhoto.id
                        }
                    }
                )
            )
        } else {
            // Keep the detail pane opaque while the invalid viewer state is
            // reconciled. A transparent fallback would expose the window
            // background for one frame before Library mode is restored.
            Surface.contentCanvas
                .task {
                    configuration.onDismiss()
                }
        }
    }
}

extension Array {
    fileprivate subscript(safe index: Int) -> Element? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
