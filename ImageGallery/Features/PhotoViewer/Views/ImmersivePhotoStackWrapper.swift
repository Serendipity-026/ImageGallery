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
    let albums: [Folder]
    let albumIDsByPhotoID: [UUID: Set<UUID>]
    let tags: [Tag]
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool
    let presentationContext: ViewerPresentationContext

    let onDismiss: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onDelete: (Photo) -> Void
    let onRestore: (Photo) -> Void
    let onError: (String) -> Void
    let onRename: (Photo) -> Void
    let onRating: (Photo, Int) -> Void
    let onSetColorLabel: (Photo, String?) -> Void
    let onUpdateNote: (Photo, String) -> Bool
    let onUpdateCaptureDate: (Photo, Date) -> Bool
    let onSetTagMembership: (Photo, Tag, Bool) -> Void
    let onSetAlbumMembership: (Photo, Folder, Bool) -> Void

    init(
        immersiveBinding: Binding<UUID?>,
        snapshot: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:],
        albums: [Folder] = [],
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:],
        tags: [Tag] = [],
        commandTokens: PhotoDetailCommandTokens,
        isInspectorPresented: Binding<Bool>,
        presentationContext: ViewerPresentationContext = .library,
        onDismiss: @escaping () -> Void,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onRestore: @escaping (Photo) -> Void = { _ in },
        onError: @escaping (String) -> Void,
        onRename: @escaping (Photo) -> Void = { _ in },
        onRating: @escaping (Photo, Int) -> Void,
        onSetColorLabel: @escaping (Photo, String?) -> Void = { _, _ in },
        onUpdateNote: @escaping (Photo, String) -> Bool,
        onUpdateCaptureDate: @escaping (Photo, Date) -> Bool = { _, _ in false },
        onSetTagMembership: @escaping (Photo, Tag, Bool) -> Void = { _, _, _ in },
        onSetAlbumMembership: @escaping (Photo, Folder, Bool) -> Void = { _, _, _ in }
    ) {
        self._immersiveBinding = immersiveBinding
        self.snapshot = snapshot
        self.metadataByPhotoID = metadataByPhotoID
        self.albumNamesByPhotoID = albumNamesByPhotoID
        self.albums = albums
        self.albumIDsByPhotoID = albumIDsByPhotoID
        self.tags = tags
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
        self.presentationContext = presentationContext
        self.onDismiss = onDismiss
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDelete = onDelete
        self.onRestore = onRestore
        self.onError = onError
        self.onRename = onRename
        self.onRating = onRating
        self.onSetColorLabel = onSetColorLabel
        self.onUpdateNote = onUpdateNote
        self.onUpdateCaptureDate = onUpdateCaptureDate
        self.onSetTagMembership = onSetTagMembership
        self.onSetAlbumMembership = onSetAlbumMembership
    }

    @ViewBuilder
    var body: some View {
        if let photoID = immersiveBinding,
           snapshot.contains(where: { $0.id == photoID }) {
            PhotoDetailView(
                photos: snapshot,
                metadataByPhotoID: metadataByPhotoID,
                albumNamesByPhotoID: albumNamesByPhotoID,
                albums: albums,
                albumIDsByPhotoID: albumIDsByPhotoID,
                tags: tags,
                commandTokens: commandTokens,
                isInspectorPresented: $isInspectorPresented,
                presentationContext: presentationContext,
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
                onRestore: onRestore,
                onError: onError,
                onRename: onRename,
                onRating: onRating,
                onSetColorLabel: onSetColorLabel,
                onUpdateNote: onUpdateNote,
                onUpdateCaptureDate: onUpdateCaptureDate,
                onSetTagMembership: onSetTagMembership,
                onSetAlbumMembership: onSetAlbumMembership
            )
        } else {
            // Keep the detail pane opaque while the invalid viewer state is
            // reconciled. A transparent fallback would expose the window
            // background for one frame before Library mode is restored.
            Surface.contentCanvas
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
