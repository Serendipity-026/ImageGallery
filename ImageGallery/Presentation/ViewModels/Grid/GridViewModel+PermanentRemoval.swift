import Foundation

extension GridViewModel {
    /// Synchronous after commit, before the deleting service next suspends.
    /// Never call exitImmersive here: it would select the deleted Viewer ID.
    func reconcilePermanentRemoval(_ purge: LibraryMutationPublication.Purge) {
        removalTombstones.record(purge)
        let previousOrder = visibleCacheValid
            ? removalTombstones.orderedIDs(in: cachedVisiblePhotos) : nil
        let previousSelection = selection
        let previousAnchor = scrollAnchorPhotoID
        allPhotos = removalTombstones.filter(allPhotos)
        cachedVisiblePhotos = removalTombstones.filter(cachedVisiblePhotos)
        cachedSelectedInVisible = removalTombstones.filter(cachedSelectedInVisible)
        cachedResolvedSingle = nil
        for id in purge.photoIDs { collectionOverviewIndex.photosByID[id] = nil }
        replaceRelationSnapshots(
            metadata: Array(metadataByPhotoID.values), memberships: albumMemberships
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
