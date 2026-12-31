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
        smartFolderName: String? = nil,
        trashRetentionDays: Int
    ) -> LibraryEmptyStatePresentation {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .init(
                icon: "magnifyingglass",
                title: hasActiveFilters ? Copy.emptyNoMatchCombined : Copy.emptyNoMatchSearch,
                subtitle: hasActiveFilters ? Copy.hintSearchAndFilterAdjust : Copy.hintSearchOther,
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

        if isRecycleBin {
            return .init(
                icon: IconNames.trash,
                title: Copy.emptyRecycleBin,
                subtitle: Copy.hintTrashAutoPurge(days: trashRetentionDays),
                action: nil
            )
        }

        switch sidebarSelection {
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
            return smartFolderNoResults(name: smartFolderName)
        case .media(let kind):
            return mediaNoResults(kind)
        case .diskFolder, .all, .albums, .tags, .duplicates, .recentlyDeleted, .none:
            return .init(
                icon: IconNames.photoOnRectangleAngled,
                title: Copy.emptyNoPhotosYet,
                subtitle: Copy.hintStartImport,
                action: .importPhotos
            )
        }
    }

    private static func smartFolderNoResults(name: String?) -> LibraryEmptyStatePresentation {
        .init(
            icon: IconNames.line3HorizontalDecreaseCircle,
            title: name.map(Copy.emptyScopedInName) ?? Copy.emptySmartFolder,
            subtitle: Copy.hintSmartFolderAdjust,
            action: .showAll
        )
    }

    private static func mediaNoResults(_ kind: LibraryMediaKind) -> LibraryEmptyStatePresentation {
        .init(
            icon: mediaIcon(for: kind),
            title: Copy.emptyScopedInName(kind.sidebarTitle),
            subtitle: kind == .webLink
                ? Copy.hintScopedWeb
                : Copy.hintScopedImport(kind.sidebarTitle),
            action: .showAll
        )
    }

    private static func mediaIcon(for kind: LibraryMediaKind) -> String {
        switch kind {
        case .image: IconNames.photo
        case .video: "film"
        case .audio: "waveform"
        case .document: "doc.text"
        case .webLink: "globe"
        }
    }
}
