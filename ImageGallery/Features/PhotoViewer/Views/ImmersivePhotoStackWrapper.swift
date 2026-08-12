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
    let metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    let albumNamesByPhotoID: [UUID: [String]]
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool

    let onDismiss: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void
    let onUpdateNote: (Photo, String) -> Bool
    let onUpdateCaptureDate: (Photo, Date) -> Bool

    init(
        immersiveBinding: Binding<UUID?>,
        snapshot: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:],
        commandTokens: PhotoDetailCommandTokens,
        isInspectorPresented: Binding<Bool>,
        onDismiss: @escaping () -> Void,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void,
        onUpdateNote: @escaping (Photo, String) -> Bool,
        onUpdateCaptureDate: @escaping (Photo, Date) -> Bool = { _, _ in false }
    ) {
        self._immersiveBinding = immersiveBinding
        self.snapshot = snapshot
        self.metadataByPhotoID = metadataByPhotoID
        self.albumNamesByPhotoID = albumNamesByPhotoID
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
        self.onDismiss = onDismiss
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDelete = onDelete
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        self.onUpdateNote = onUpdateNote
        self.onUpdateCaptureDate = onUpdateCaptureDate
    }

    @ViewBuilder
    var body: some View {
        if let photoID = immersiveBinding,
           snapshot.contains(where: { $0.id == photoID }) {
            PhotoDetailView(
                photos: snapshot,
                metadataByPhotoID: metadataByPhotoID,
                albumNamesByPhotoID: albumNamesByPhotoID,
                commandTokens: commandTokens,
                isInspectorPresented: $isInspectorPresented,
                currentIndex: Binding<Int>(
                    get: { snapshot.firstIndex(where: { $0.id == photoID }) ?? 0 },
                    set: { newValue in
                        if let newPhoto = snapshot[safe: newValue] {
                            immersiveBinding = newPhoto.id
                        }
                    }
                ),
                onPrevious: onPrevious,
                onNext: onNext,
                onDismiss: onDismiss,
                onDelete: onDelete,
                onError: onError,
                onFavorite: onFavorite,
                onRating: onRating,
                onUpdateNote: onUpdateNote,
                onUpdateCaptureDate: onUpdateCaptureDate
            )
        } else {
            // Keep the detail pane opaque while the invalid viewer state is
            // reconciled. A transparent fallback would expose the window
            // background for one frame before Library mode is restored.
            Surface.viewerCanvas
                .task {
                    onDismiss()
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
