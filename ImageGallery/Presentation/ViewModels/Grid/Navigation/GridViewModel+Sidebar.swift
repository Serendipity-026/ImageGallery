//
//  GridViewModel+Sidebar.swift
//  ImageGallery
//
//  Compatibility surface for sidebar-derived entities and filter flags. The
//  implementation lives in `GridSidebarEntityResolver`.
//

import SwiftUI

extension GridViewModel {
    /// Sidebar entity resolution bound to this model.
    var sidebarEntities: GridSidebarEntityResolver { GridSidebarEntityResolver(grid: self) }

    var currentFolder: Folder? { sidebarEntities.currentFolder }
    var currentTag: Tag? { sidebarEntities.currentTag }
    var currentSmartFolder: SmartFolder? { sidebarEntities.currentSmartFolder }
    var smartFolderFilter: FilterState? { sidebarEntities.smartFolderFilter }
    var filterUnfiled: Bool { sidebarEntities.filterUnfiled }
    var filterDuplicates: Bool { sidebarEntities.filterDuplicates }
    var filterRecent7Days: Bool { sidebarEntities.filterRecent7Days }
    var filterLargeFiles: Bool { sidebarEntities.filterLargeFiles }
    var filterInTrash: Bool { sidebarEntities.filterInTrash }
}
