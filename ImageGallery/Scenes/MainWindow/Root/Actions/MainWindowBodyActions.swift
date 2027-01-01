//
//  MainWindowBodyActions.swift
//  ImageGallery
//
//  Window-scoped action closures used by the main-window modifier pipeline.
//  Keeping these actions grouped keeps view modifiers independent from
//  ContentViewModel/GridViewModel wiring details.
//

import SwiftUI

/// Callback set consumed by the main-window modifier configuration.
// swift6-mode-scan: ignore unchecked_sendable_misuse
// This struct intentionally stores UI callback closures; they are invoked from
// the main-window pipeline on the main actor rather than transferred cross-actor.
// Sync discipline: closure set assembled and invoked on the main actor by the main-window pipeline.
struct MainWindowBodyActions: @unchecked Sendable {
    // MARK: - Import / Sidebar Creation
    var onImport: () -> Void
    var onNewFolder: () -> Void
    var onCreateFolder: () -> Void
    var onNewTag: () -> Void
    var onCreateTag: () -> Void
    var onConfirmSkipDuplicates: () -> Void
    var onConfirmImportAllDuplicates: () -> Void
    var onCancelDuplicateImport: () -> Void

    // MARK: - View
    var onResetFilters: () -> Void
    var onCopy: () -> Void
    var onToggleSortDirection: () -> Void
    var onToggleSidebar: () -> Void

    // MARK: - Photo Action
    var onSetRating: (Int) -> Void
    var onDelete: () -> Void
    var onSelectAll: () -> Void

    // MARK: - Zoom
    var onZoomIn: () -> Void
    var onZoomOut: () -> Void
    var onResetZoom: () -> Void

    // MARK: - Export / Return
    var onExport: () -> Void
    var onReturn: () -> Void

    // MARK: - Batch / Trash
    var onBatchDelete: () -> Void
    var onEmptyTrash: () -> Void

    // MARK: - Selection / Sidebar
    var onSelectionEscape: () -> Void
    var onRestoreSelection: () -> SidebarSelection?
    var onSerializeSidebarSelection: (SidebarSelection?) -> String
    var onClearSelectionOnFilterChange: () -> Void

    // MARK: - Lifecycle
    var onPurgeExpiredTrashOnStartup: () -> Void
    var onCheckStorage: () -> Void
    var onConsumePendingPhotoId: () -> Void
    var onCheckLegacyMigrationFailed: () -> Void
}
