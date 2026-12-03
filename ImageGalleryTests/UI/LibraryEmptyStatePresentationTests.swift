//
//  LibraryEmptyStatePresentationTests.swift
//  ImageGalleryTests
//

import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct LibraryEmptyStatePresentationTests {
    @Test func emptyLibraryOffersImport() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "",
            hasActiveFilters: false,
            sidebarSelection: .all,
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.emptyNoPhotosYet)
        #expect(result.action == LibraryEmptyStateAction.importPhotos)
    }

    @Test func searchTakesPrecedenceOverTheSidebarScope() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "sunset",
            hasActiveFilters: false,
            sidebarSelection: .folder(UUID()),
            folderName: "旅行",
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.emptyNoMatchSearch)
        #expect(result.action == LibraryEmptyStateAction.clearSearch)
    }

    @Test func activeFiltersOfferToClearOnlyTheFilters() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "",
            hasActiveFilters: true,
            sidebarSelection: .tag(UUID()),
            tagName: "海边",
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.emptyNoMatchFilter)
        #expect(result.action == LibraryEmptyStateAction.clearFilters)
    }

    @Test func emptyAlbumOffersToReturnToAllPhotos() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "",
            hasActiveFilters: false,
            sidebarSelection: .folder(UUID()),
            folderName: "旅行",
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.emptyFolderInName("旅行"))
        #expect(result.action == LibraryEmptyStateAction.showAll)
    }

    @Test func emptyMediaScopeNamesTheMediaKindInsteadOfFilters() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "",
            hasActiveFilters: false,
            sidebarSelection: .media(.audio),
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.emptyScopedInName("音频"))
        #expect(result.subtitle == Copy.hintScopedImport("音频"))
        #expect(result.action == LibraryEmptyStateAction.showAll)
    }

    @Test func emptySmartFolderUsesItsNameAndFolderSpecificHint() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "",
            hasActiveFilters: false,
            sidebarSelection: .smartFolder(UUID()),
            smartFolderName: "精选",
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.emptyScopedInName("精选"))
        #expect(result.subtitle == Copy.hintSmartFolderAdjust)
        #expect(result.action == LibraryEmptyStateAction.showAll)
    }
}
