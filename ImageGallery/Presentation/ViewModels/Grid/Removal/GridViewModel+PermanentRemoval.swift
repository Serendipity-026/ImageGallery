//
//  GridViewModel+PermanentRemoval.swift
//  ImageGallery
//

import Foundation

extension GridViewModel {
    /// Synchronous after commit, before the deleting service next suspends.
    /// Never call exitImmersive here: it would select the deleted Viewer ID.
    func reconcilePermanentRemoval(_ purge: LibraryMutationPublication.Purge) {
        removalTombstones.record(purge)
        let previousOrder =
            photoCache.isVisibleValid
            ? removalTombstones.orderedIDs(in: photoCache.visiblePhotos) : nil
        let previousSelection = selection
        let previousAnchor = scrollAnchorPhotoID
        allPhotos = removalTombstones.filter(allPhotos)
        photoCache.visiblePhotos = removalTombstones.filter(photoCache.visiblePhotos)
        selectionCache.selectedInVisible = removalTombstones.filter(selectionCache.selectedInVisible)
        selectionCache.resolvedSingle = nil
        for id in purge.photoIDs { collectionOverviewIndex.photosByID[id] = nil }
        replaceRelationSnapshots(
            metadata: Array(metadataByPhotoID.values), memberships: albumIndex.memberships
        )
        let state = PhotoRemovalReconciliation(
            orderedPhotoIDs: previousOrder ?? visiblePhotos.map(\.id),
            removed: purge.photoIDs, selection: previousSelection,
            immersivePhotoID: immersivePhotoID, keyboardFocusedPhotoID: keyboardFocusedPhotoID,
            scrollAnchorPhotoID: previousAnchor
        )
        selection = state.selection
        immersivePhotoID = state.immersivePhotoID
        keyboardFocusedPhotoID = state.keyboardFocusedPhotoID
        scrollAnchorPhotoID = state.scrollAnchorPhotoID
    }
}
