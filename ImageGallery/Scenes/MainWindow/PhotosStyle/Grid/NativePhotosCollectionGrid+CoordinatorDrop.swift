import AppKit
import SwiftUI

extension NativePhotosCollectionGrid.Coordinator {
        // No `pasteboardWriterForItemAt`: thumbnails are not a drag source.
        // Any drag in this view is handled by NativePhotoCollectionView's
        // marquee logic, so photos can never be dragged out of the library.

        func collectionView(
            _ collectionView: NSCollectionView,
            draggingSession session: NSDraggingSession,
            willBeginAt screenPoint: NSPoint,
            forItemsAt indexPaths: Set<IndexPath>
        ) {
            session.draggingFormation = indexPaths.count > 1 ? .pile : .none
            session.animatesToStartingPositionsOnCancelOrFail = true
        }
        func collectionView(
            _ collectionView: NSCollectionView,
            validateDrop draggingInfo: NSDraggingInfo,
            proposedIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
            dropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>
        ) -> NSDragOperation {
            // Do not re-import the collection view's own exported file URLs.
            guard draggingInfo.draggingSource as AnyObject? !== collectionView else {
                isDropTargeted?.wrappedValue = false
                return []
            }
            let containsFileURL = draggingInfo.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            isDropTargeted?.wrappedValue = containsFileURL
            return containsFileURL ? .copy : []
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            acceptDrop draggingInfo: NSDraggingInfo,
            indexPath: IndexPath,
            dropOperation: NSCollectionView.DropOperation
        ) -> Bool {
            defer { isDropTargeted?.wrappedValue = false }
            guard let urls = draggingInfo.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] else {
                return false
            }
            return onDrop?(urls.map { NSItemProvider(object: $0 as NSURL) }) ?? false
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            draggingSession session: NSDraggingSession,
            endedAt screenPoint: NSPoint,
            dragOperation operation: NSDragOperation
        ) {
            isDropTargeted?.wrappedValue = false
        }
}
