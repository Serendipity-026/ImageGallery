//
//  WorkspaceSubtitlePolicyTests.swift
//  ImageGalleryTests
//
//  The window title area carries one short status line: the selection while
//  one exists, otherwise the scope size. A page-specific sentence must never
//  reach it, because the title area then reads as a second information bar.
//

import Foundation
import Testing
@testable import ImageGallery

@MainActor
@Suite("Workspace subtitle")
struct WorkspaceSubtitlePolicyTests {

    @Test func selectionTakesPrecedenceOverScopeSize() {
        let subtitle = WorkspaceSubtitlePolicy.subtitle(selectedCount: 3, totalCount: 480)
        #expect(subtitle == Copy.selectedCount(3))
    }

    @Test func emptySelectionReportsScopeSize() {
        let subtitle = WorkspaceSubtitlePolicy.subtitle(selectedCount: 0, totalCount: 480)
        #expect(subtitle == Copy.workspacePhotoCount(480))
        #expect(!subtitle.isEmpty)
    }

    @Test func singleSelectionReportsOne() {
        #expect(
            WorkspaceSubtitlePolicy.subtitle(selectedCount: 1, totalCount: 12)
                == Copy.selectedCount(1)
        )
    }

    @Test func emptyScopeStillProducesReadableCount() {
        let subtitle = WorkspaceSubtitlePolicy.subtitle(selectedCount: 0, totalCount: 0)
        #expect(subtitle == Copy.workspacePhotoCount(0))
    }

    @Test func negativeCountsClampToZero() {
        #expect(
            WorkspaceSubtitlePolicy.subtitle(selectedCount: 0, totalCount: -5)
                == Copy.workspacePhotoCount(0)
        )
    }

    @Test func overviewDestinationsContributeNoSubtitle() {
        // Albums and Tags list collections, not photos. A photo tally there
        // described a scope that is not on screen and rendered as a second
        // information bar below the toolbar.
        for selection in [SidebarSelection.albums, .tags] {
            #expect(
                WorkspaceSubtitlePolicy.subtitle(
                    for: selection, selectedCount: 0, totalCount: 480
                ).isEmpty
            )
            #expect(
                WorkspaceSubtitlePolicy.subtitle(
                    for: selection, selectedCount: 3, totalCount: 480
                ).isEmpty
            )
            #expect(WorkspaceSubtitlePolicy.isCollectionOverview(selection))
        }
    }

    @Test func photoScopesKeepTheirCount() {
        let photoScopes: [SidebarSelection] = [
            .all, .favorites, .unfiled, .duplicates, .recent7Days, .largeFiles,
            .folder(UUID()), .tag(UUID()), .recentlyDeleted, .smartFolder(UUID()),
        ]
        for selection in photoScopes {
            #expect(!WorkspaceSubtitlePolicy.isCollectionOverview(selection))
            #expect(
                WorkspaceSubtitlePolicy.subtitle(
                    for: selection, selectedCount: 0, totalCount: 42
                ) == Copy.workspacePhotoCount(42)
            )
        }
    }
}
