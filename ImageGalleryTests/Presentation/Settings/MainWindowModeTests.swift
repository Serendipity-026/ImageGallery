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
            viewerFilename: nil,
            immersiveIndex: 0,
            viewerItemCount: 12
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
            viewerFilename: nil,
            immersiveIndex: 0,
            viewerItemCount: 3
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
            viewerFilename: "现场记录.pdf",
            immersiveIndex: 2,
            viewerItemCount: 7
        )

        #expect(mode == .viewer(
            filename: "现场记录.pdf",
            position: 3,
            total: 7,
            context: .recentlyDeleted
        ))
        #expect(mode.contentMode == .viewer)
        #expect(mode.title == "现场记录.pdf · 3 / 7")
        // A viewer opened from the recycle bin keeps its own toolbar subset.
        #expect(mode.toolbarMode == .recycleBinViewer)
    }

    @Test func viewerModeNormalizesInvalidCountsForStableChrome() {
        let mode = MainWindowMode.resolve(
            sidebarSelection: .all,
            libraryTitle: "全部照片",
            immersivePhotoID: UUID(),
            viewerFilename: nil,
            immersiveIndex: -1,
            viewerItemCount: -1
        )

        #expect(mode == .viewer(
            filename: "全部照片",
            position: 0,
            total: 0,
            context: .library
        ))
        #expect(mode.title == "全部照片")
    }
}
