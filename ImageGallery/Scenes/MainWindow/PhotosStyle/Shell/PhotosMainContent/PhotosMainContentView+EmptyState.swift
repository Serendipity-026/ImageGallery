import SwiftUI

extension PhotosMainContentView {

    var isLibraryEmptyStatePresented: Bool {
        !model.grid.filterDuplicates
            && model.sidebarSelection != .albums
            && model.sidebarSelection != .tags
            && !isViewerPresented
            && model.grid.visiblePhotos.isEmpty
    }

    var libraryEmptyState: some View {
        let presentation = LibraryEmptyStateResolver.resolve(
            isRecycleBin: mode == .recycleBin,
            searchText: model.grid.presentedSearchText,
            hasActiveFilters: model.filterState.isActive,
            sidebarSelection: model.sidebarSelection,
            folderName: model.grid.currentFolder?.name,
            tagName: model.grid.currentTag?.name,
            smartFolderName: model.grid.currentSmartFolder?.name,
            trashRetentionDays: model.settings.trashRetentionDays
        )
        return EmptyStateView(
            icon: presentation.icon,
            title: presentation.title,
            subtitle: presentation.subtitle,
            style: .neutral,
            primaryAction: emptyStateAction(for: presentation.action),
            secondaryAction: emptyStateAction(for: presentation.secondaryAction),
            useNativeStyle: true
        )
        // The retained grid/list remains mounted for a smooth return, but an
        // empty state is a full page replacement. Give it the same native
        // canvas as the Library so thumbnails cannot show through around the
        // centered ContentUnavailableView during or after its transition.
        .background(Surface.contentCanvas)
        .accessibilityIdentifier("libraryEmptyState")
    }


    private func emptyStateAction(for action: LibraryEmptyStateAction?) -> EmptyStateView.Action? {
        guard let action else { return nil }
        switch action {
        case .importPhotos:
            return .init(label: Copy.importAction, systemImage: IconNames.squareAndArrowDown) {
                model.importVM.startImport()
            }
        case .clearSearch:
            return .init(label: Copy.clearSearch, systemImage: IconNames.xmarkCircle) {
                model.grid.searchText = ""
            }
        case .clearFilters:
            return .init(label: Copy.activeFiltersClear, systemImage: IconNames.xmarkCircle) {
                model.setFilterState(.empty)
            }
        case .showAll:
            return .init(label: Copy.viewAll, systemImage: IconNames.photoOnRectangleAngled) {
                model.grid.resetFilters()
            }
        }
    }
}

