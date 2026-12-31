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

    @Test(arguments: [0, 1, 2, 100])
    func localizedCounts(_ count: Int) {
        for text in [Copy.Navigation.workspacePhotoCount(count), Copy.Accessibility.a11yGridPhotoCount(count),
                     Copy.Batch.toastMovedToRecycleBinCount(count), Copy.Action.restoredShort(count),
                     Copy.Action.permanentlyDeleted(count), Copy.Batch.undoRestore(count)] {
            #expect(text.contains(String(count)))
            #expect(!text.contains("%"))
            if count == 1 { #expect(!text.contains("1 items")) }
        }
    }

    @Test(arguments: [1, 7, 30, 90])
    func retentionMatchesSettings(_ days: Int) {
        let duration = Copy.Models.trashRetentionDays(days)
        #expect(duration.contains(String(days)))
        if days == 1 { #expect(!duration.contains("1 days")) }
        for text in [Copy.Feedback.deletePhotosConfirm(retentionDays: days), Copy.Library.hintTrashAutoPurge(days: days),
                     Copy.Action.movedToRecycleBin(retentionDays: days), Copy.Feedback.autoDeleteAfterDays(days),
                     Copy.Feedback.duplicatesExplanation(retentionDays: days)] {
            #expect(text.contains(duration))
            #expect(!text.contains("%"))
        }
    }

    @Test func selectionTakesPrecedenceOverScopeSize() {
        let subtitle = WorkspaceSubtitlePolicy.subtitle(selectedCount: 3, totalCount: 480)
        #expect(subtitle == Copy.Panel.selectedCount(3))
    }

    @Test func emptySelectionReportsScopeSize() {
        let subtitle = WorkspaceSubtitlePolicy.subtitle(selectedCount: 0, totalCount: 480)
        #expect(subtitle == Copy.Navigation.workspacePhotoCount(480))
        #expect(!subtitle.isEmpty)
    }

    @Test func singleSelectionReportsOne() {
        #expect(
            WorkspaceSubtitlePolicy.subtitle(selectedCount: 1, totalCount: 12)
                == Copy.Panel.selectedCount(1)
        )
    }

    @Test func emptyScopeStillProducesReadableCount() {
        let subtitle = WorkspaceSubtitlePolicy.subtitle(selectedCount: 0, totalCount: 0)
        #expect(subtitle == Copy.Navigation.workspacePhotoCount(0))
    }

    @Test func negativeCountsClampToZero() {
        #expect(
            WorkspaceSubtitlePolicy.subtitle(selectedCount: 0, totalCount: -5)
                == Copy.Navigation.workspacePhotoCount(0)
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
            .all, .unfiled, .duplicates, .recent7Days, .largeFiles,
            .folder(UUID()), .tag(UUID()), .recentlyDeleted, .smartFolder(UUID()),
        ]
        for selection in photoScopes {
            #expect(!WorkspaceSubtitlePolicy.isCollectionOverview(selection))
            #expect(
                WorkspaceSubtitlePolicy.subtitle(
                    for: selection, selectedCount: 0, totalCount: 42
                ) == Copy.Navigation.workspacePhotoCount(42)
            )
        }
    }
}
