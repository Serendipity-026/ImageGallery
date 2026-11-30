//
//  RecentPhotoNavigationTests.swift
//  ImageGalleryTests
//
//  NP-106: File > Open Recent navigates inside ImageGallery.
//

import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct RecentPhotoNavigationTests {
    @Test func opensLibraryPhotoAndClearsFilteringContext() {
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        let photo = makePhoto(path: "/tmp/np106-library.jpg")
        model.grid.replaceAllPhotos([photo])
        model.sidebarSelection = .largeFiles
        model.filterState = FilterState(minRating: 5)
        model.grid.searchText = "hidden"

        let opened = model.grid.openRecentPhoto(at: photo.fileURL)

        #expect(opened)
        #expect(model.sidebarSelection == .all)
        #expect(model.filterState == .empty)
        #expect(model.grid.searchText.isEmpty)
        #expect(model.grid.selection.singleSelectedID == photo.id)
        #expect(model.grid.immersivePhotoID == photo.id)
    }

    @Test func opensTrashedRecentPhotoInRecentlyDeleted() {
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        let photo = makePhoto(path: "/tmp/np106-trash.jpg")
        photo.trashedAt = Date()
        model.grid.replaceAllPhotos([photo])

        let opened = model.grid.openRecentPhoto(at: photo.fileURL)

        #expect(opened)
        #expect(model.sidebarSelection == .recentlyDeleted)
        #expect(model.grid.immersivePhotoID == photo.id)
    }

    @Test func missingLibraryRecordDoesNotChangeNavigation() {
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        model.sidebarSelection = .recent7Days

        let opened = model.grid.openRecentPhoto(
            at: URL(fileURLWithPath: "/tmp/not-in-library.jpg")
        )

        #expect(!opened)
        #expect(model.sidebarSelection == .recent7Days)
        #expect(model.grid.immersivePhotoID == nil)
    }

    @Test func managedStoragePrefixIsHiddenFromRecentMenuLabel() {
        let managed = URL(fileURLWithPath:
            "/tmp/256405B2-7E03-4BBF-A270-A475D72F1147_import-fixture.png")
        let ordinary = URL(fileURLWithPath: "/tmp/family_photo.png")

        #expect(RecentPhotosStore.displayName(for: managed) == "import-fixture.png")
        #expect(RecentPhotosStore.displayName(for: ordinary) == "family_photo.png")
    }

    @Test func legacySourceURLOpensOnlyWhenFilenameIsUnique() {
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        let managed = makePhoto(path:
            "/managed/256405B2-7E03-4BBF-A270-A475D72F1147_legacy.png")
        managed.filename = "legacy.png"
        model.grid.replaceAllPhotos([managed])

        #expect(model.grid.openRecentPhoto(
            at: URL(fileURLWithPath: "/old-source/legacy.png")
        ))

        let duplicate = makePhoto(path:
            "/managed/8BA609F7-4214-418A-BC2B-D63D597F0E18_legacy.png")
        duplicate.filename = "legacy.png"
        model.grid.replaceAllPhotos([managed, duplicate])
        model.grid.exitImmersive()

        #expect(!model.grid.openRecentPhoto(
            at: URL(fileURLWithPath: "/old-source/legacy.png")
        ))
    }

    private func makePhoto(path: String) -> Photo {
        Photo(
            filename: URL(fileURLWithPath: path).lastPathComponent,
            fileURL: URL(fileURLWithPath: path),
            fileSize: 1,
            width: 1,
            height: 1
        )
    }
}
