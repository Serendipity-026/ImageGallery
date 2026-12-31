//
//  PhotoDetailConfiguration.swift
//  ImageGallery
//
//  Data sources and callbacks the viewer needs from its host. Grouping them
//  keeps PhotoDetailView and ImmersivePhotoStackWrapper from declaring and
//  forwarding the same twenty properties.
//

import Foundation

struct PhotoDetailConfiguration {
    var metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:]
    var albumNamesByPhotoID: [UUID: [String]] = [:]
    var albums: [Folder] = []
    var albumIDsByPhotoID: [UUID: Set<UUID>] = [:]
    var tags: [Tag] = []
    var presentationContext: ViewerPresentationContext = .library

    var onDismiss: () -> Void = {}
    var onPrevious: () -> Void = {}
    var onNext: () -> Void = {}
    var onDelete: (Photo) -> Void = { _ in }
    var onRestore: (Photo) -> Void = { _ in }
    var onError: (String) -> Void = { _ in }
    var onRename: (Photo) -> Void = { _ in }
    var onRating: (Photo, Int) -> Void = { _, _ in }
    var onSetColorLabel: (Photo, String?) -> Void = { _, _ in }
    var onUpdateNote: (Photo, String) -> Bool = { _, _ in false }
    var onUpdateCaptureDate: (Photo, Date) -> Bool = { _, _ in false }
    var onSetTagMembership: (Photo, Tag, Bool) -> Void = { _, _, _ in }
    var onSetAlbumMembership: (Photo, Folder, Bool) -> Void = { _, _, _ in }
}
