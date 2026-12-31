//
//  WorkspaceSubtitlePolicy.swift
//  ImageGallery
//
//  The window title area carries exactly one short status line. Keeping the
//  rule in one pure value prevents any page from growing an extra narrative
//  header under the toolbar.
//

import Foundation

@MainActor
enum WorkspaceSubtitlePolicy {
    /// Selection wins while it exists because it is the most actionable
    /// state; otherwise the scope size answers "how much is there" without a
    /// second line of prose. A page-specific hint never belongs here — it
    /// would read as a second information bar below the toolbar.
    static func subtitle(selectedCount: Int, totalCount: Int) -> String {
        if selectedCount > 0 {
            return Copy.Panel.selectedCount(selectedCount)
        }
        return Copy.Navigation.workspacePhotoCount(max(0, totalCount))
    }

    /// Overview destinations list albums and tags, not photos. They own their
    /// own toolbar and their own counts, so a photo tally in the title area
    /// describes a scope that is not on screen — it renders as a stray
    /// information bar under the toolbar. Those pages contribute no subtitle
    /// at all, the same way Viewer does.
    static func subtitle(
        for selection: SidebarSelection?,
        selectedCount: Int,
        totalCount: Int
    ) -> String {
        guard !isCollectionOverview(selection) else { return "" }
        return subtitle(selectedCount: selectedCount, totalCount: totalCount)
    }

    /// `nil` means the window has not resolved a destination yet; that is the
    /// photo browser's default scope and keeps its count.
    static func isCollectionOverview(_ selection: SidebarSelection?) -> Bool {
        switch selection {
        case .diskFolder?, .albums?, .tags?:
            true
        default:
            false
        }
    }
}
