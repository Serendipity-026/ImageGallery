import SwiftUI

extension PhotosMainContentView {
    var isLibraryEmptyStatePresented: Bool {
        !model.grid.filterDuplicates
            && model.sidebarSelection != .albums
            && model.sidebarSelection != .tags
            && !isViewerPresented
            && model.grid.visiblePhotos.isEmpty
    }
}
