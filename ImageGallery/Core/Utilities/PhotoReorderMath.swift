//
//  PhotoReorderMath.swift
//  ImageGallery
//
//  Pure drag-reorder calculations shared by the grid and unit tests.
//

import Foundation

enum PhotoReorderMath {
    /// Calculates the dragged source indices and the destination after removing them.
    static func compute(
        photoCount: Int,
        source: IndexSet,
        destination: Int,
        isPhotoSelectedAt: (Int) -> Bool
    ) -> (allSources: IndexSet, adjustedDest: Int) {
        let allSources: IndexSet
        if source.count == 1, let draggedIndex = source.first, isPhotoSelectedAt(draggedIndex) {
            let allSelectedIndices = (0..<photoCount).filter { isPhotoSelectedAt($0) }
            allSources = allSelectedIndices.count > 1
                ? IndexSet(allSelectedIndices)
                : source
        } else {
            allSources = source
        }

        let sourcesBeforeDestination = allSources.filter { $0 < destination }.count
        let adjustedDestination = destination - sourcesBeforeDestination
        let maximumDestination = max(0, photoCount - allSources.count)

        return (
            allSources,
            min(max(0, adjustedDestination), maximumDestination)
        )
    }
}
