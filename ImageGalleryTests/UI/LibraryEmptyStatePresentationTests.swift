//
//  LibraryEmptyStatePresentationTests.swift
//  ImageGalleryTests
//

import Foundation
import Testing

@testable import ImageGallery

@MainActor
struct LibraryEmptyStatePresentationTests {
    @Test func emptyRecycleBinExplainsRetentionWithoutAnAction() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: true, searchText: " \n", hasActiveFilters: false,
            sidebarSelection: .recentlyDeleted, trashRetentionDays: 14
        )

        #expect(result.title == Copy.Feedback.emptyRecycleBin)
        #expect(result.subtitle == Copy.Library.hintTrashAutoPurge(days: 14))
        #expect(result.action == nil)
        #expect(result.secondaryAction == nil)
    }

    @Test func emptyNamedTagOffersAPathBackToAllItems() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false, searchText: "", hasActiveFilters: false,
            sidebarSelection: .tag(UUID()), tagName: "素材", trashRetentionDays: 30
        )

        #expect(result.title == Copy.Feedback.emptyTagInName("素材"))
        #expect(result.action == .showAll)
        #expect(result.secondaryAction == nil)
    }

    @Test func recycleBinSearchDoesNotClaimTheBinIsEmpty() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: true, searchText: "example", hasActiveFilters: true,
            sidebarSelection: .recentlyDeleted, trashRetentionDays: 30
        )
        #expect(result.title == Copy.Feedback.emptyNoMatchCombined)
        #expect(result.subtitle == Copy.Feedback.hintSearchAndFilterAdjust)
        #expect(result.action == .clearSearch)
        #expect(result.secondaryAction == .clearFilters)
    }

    @Test func emptyLibraryOffersImport() {
        let result = LibraryEmptyStateResolver.resolve(
            isRecycleBin: false,
            searchText: "",
            hasActiveFilters: false,
            sidebarSelection: .all,
            trashRetentionDays: 30
        )

        #expect(result.title == Copy.Feedback.emptyNoPhotosYet)
        #expect(result.subtitle == Copy.Feedback.hintStartImport)
        #expect(result.secondaryAction == nil)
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

        #expect(result.title == Copy.Feedback.emptyNoMatchSearch)
        #expect(result.subtitle == Copy.Feedback.hintSearchOther)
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

        #expect(result.title == Copy.Feedback.emptyNoMatchFilter)
        #expect(result.subtitle == Copy.Feedback.hintFilterAdjust)
        #expect(result.secondaryAction == nil)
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

        #expect(result.title == Copy.Feedback.emptyFolderInName("旅行"))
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

        let mediaName = LibraryMediaKind.audio.sidebarTitle
        #expect(result.title == Copy.Feedback.emptyScopedInName(mediaName))
        #expect(result.subtitle == Copy.Feedback.hintScopedImport(mediaName))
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

        #expect(result.title == Copy.Feedback.emptyScopedInName("精选"))
        #expect(result.subtitle == Copy.Feedback.hintSmartFolderAdjust)
        #expect(result.action == LibraryEmptyStateAction.showAll)
    }
}
