//
//  MainWindowModeTests.swift
//  ImageGalleryTests
//

import Foundation
import Testing
@testable import ImageGallery

@MainActor
@Suite("Main window presentation mode")
struct MainWindowModeTests {
    @Test func libraryModeDrivesContentTitleAndToolbar() {
        let mode = MainWindowMode.resolve(
            sidebarSelection: .all,
            libraryTitle: "全部照片",
            immersivePhotoID: nil,
            immersiveDateText: nil,
            immersiveIndex: 0,
            visiblePhotoCount: 12
        )

        #expect(mode == .library(title: "全部照片"))
        #expect(mode.contentMode == .library)
        #expect(mode.title == "全部照片")
        #expect(mode.toolbarMode == .library)
    }

    @Test func recycleBinModeHasExplicitPresentation() {
        let mode = MainWindowMode.resolve(
            sidebarSelection: .recentlyDeleted,
            libraryTitle: "ignored",
            immersivePhotoID: nil,
            immersiveDateText: nil,
            immersiveIndex: 0,
            visiblePhotoCount: 3
        )

        #expect(mode == .recycleBin)
        #expect(mode.contentMode == .library)
        #expect(mode.title == Term.recycleBin)
        #expect(mode.toolbarMode == .recycleBin)
    }

    @Test func viewerModeTakesPrecedenceOverRecycleBin() {
        let photoID = UUID()
        let mode = MainWindowMode.resolve(
            sidebarSelection: .recentlyDeleted,
            libraryTitle: Term.recycleBin,
            immersivePhotoID: photoID,
            immersiveDateText: "2026年7月16日",
            immersiveIndex: 2,
            visiblePhotoCount: 7
        )

        #expect(mode == .viewer(
            dateText: "2026年7月16日",
            position: 3,
            total: 7,
            context: .recentlyDeleted
        ))
        #expect(mode.contentMode == .viewer)
        #expect(mode.title == "2026年7月16日 · 3 / 7")
        // A viewer opened from the recycle bin keeps its own toolbar subset.
        #expect(mode.toolbarMode == .recycleBinViewer)
    }

    @Test func viewerModeNormalizesInvalidCountsForStableChrome() {
        let mode = MainWindowMode.resolve(
            sidebarSelection: .all,
            libraryTitle: "全部照片",
            immersivePhotoID: UUID(),
            immersiveDateText: nil,
            immersiveIndex: -1,
            visiblePhotoCount: -1
        )

        #expect(mode == .viewer(
            dateText: "全部照片",
            position: 1,
            total: 0,
            context: .library
        ))
        #expect(mode.title == "全部照片 · 1 / 0")
    }
}
