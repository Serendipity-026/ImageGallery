//
//  LibraryEmptyStatePresentation.swift
//  ImageGallery
//
//  Resolves the library's empty states without coupling their copy or actions
//  to a particular presentation (grid or list).
//

import Foundation

enum LibraryEmptyStateAction: Equatable {
    case importPhotos
    case clearSearch
    case clearFilters
    case showAll
}

struct LibraryEmptyStatePresentation: Equatable {
    let icon: String
    let title: String
    let subtitle: String
    let action: LibraryEmptyStateAction?
    /// When search and structured filters are both active, expose both
    /// reversible causes instead of making the user clear them one at a time.
    var secondaryAction: LibraryEmptyStateAction? = nil
}

enum LibraryEmptyStateResolver {
    static func resolve(
        isRecycleBin: Bool,
        searchText: String,
        hasActiveFilters: Bool,
        sidebarSelection: SidebarSelection?,
        folderName: String? = nil,
        tagName: String? = nil,
        trashRetentionDays: Int
    ) -> LibraryEmptyStatePresentation {
        if isRecycleBin {
            return .init(
                icon: IconNames.trash,
                title: Copy.emptyRecycleBin,
                subtitle: Copy.hintTrashAutoPurge(days: trashRetentionDays),
                action: nil
            )
        }

        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .init(
                icon: "magnifyingglass",
                title: Copy.emptyNoMatchSearch,
                subtitle: Copy.hintSearchOther,
                action: .clearSearch,
                secondaryAction: hasActiveFilters ? .clearFilters : nil
            )
        }

        if hasActiveFilters {
            return .init(
                icon: IconNames.line3HorizontalDecreaseCircle,
                title: Copy.emptyNoMatchFilter,
                subtitle: Copy.hintFilterAdjust,
                action: .clearFilters
            )
        }

        switch sidebarSelection {
        case .favorites:
            return .init(
                icon: "heart",
                title: Copy.emptyFavorites,
                subtitle: Copy.hintAddFavorite,
                action: .showAll
            )
        case .unfiled:
            return .init(
                icon: IconNames.folder,
                title: Copy.emptyUnfiled,
                subtitle: Copy.hintMoveToFolder,
                action: .showAll
            )
        case .folder:
            return .init(
                icon: IconNames.folder,
                title: folderName.map(Copy.emptyFolderInName) ?? Copy.emptyFolder,
                subtitle: Copy.hintAutoImportToFolder,
                action: .showAll
            )
        case .tag:
            return .init(
                icon: IconNames.tag,
                title: tagName.map(Copy.emptyTagInName) ?? Copy.emptyTag,
                subtitle: Copy.hintAddTagInDetail,
                action: .showAll
            )
        case .recent7Days:
            return .init(
                icon: IconNames.clockArrowCirclepath,
                title: Copy.emptyRecent7Days,
                subtitle: Copy.hintRecent7Days,
                action: .showAll
            )
        case .largeFiles:
            return .init(
                icon: IconNames.photo,
                title: Copy.emptyLargeFiles,
                subtitle: Copy.hintLargeFiles,
                action: .showAll
            )
        case .smartFolder:
            return scopedNoResults()
        case .all, .albums, .tags, .duplicates, .recentlyDeleted, .none:
            return .init(
                icon: IconNames.photoOnRectangleAngled,
                title: Copy.emptyNoPhotosYet,
                subtitle: Copy.hintStartImport,
                action: .importPhotos
            )
        }
    }

    private static func scopedNoResults() -> LibraryEmptyStatePresentation {
        .init(
            icon: IconNames.line3HorizontalDecreaseCircle,
            title: Copy.emptyNoMatchFilter,
            subtitle: Copy.hintFilterAdjust,
            action: .showAll
        )
    }
}
