//
//  ContentViewModel.swift
//  ImageGallery
//
//  Main-window content state for core navigation, settings, imports, grid coordination,
//  toasts, and persistent error presentation.

import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import os

/// Main-window business model that owns core state and coordinates grid/import submodels.
@MainActor
@Observable
final class ContentViewModel {
    // MARK: - Submodels

    /// Grid business model for selection, visible photos, photo actions, zoom, and sorting.
    let grid: GridViewModel

    /// Import business model for startup import, drop handling, duplicate checks, and progress.
    let importVM: ImportViewModel

    // MARK: - Shared Data

    /// Shared settings instance used by the main view, menus, settings view, and submodels.
    let settings: UserSettings

    /// App-managed originals storage injected once at the main-window boundary.
    @ObservationIgnored let photoStorage: PhotoStorage

    /// SwiftData context injected at init when available, and refreshed by the view task.
    @ObservationIgnored var modelContext: ModelContext? = nil {
        didSet { observeLibraryMutations() }
    }
    @ObservationIgnored private var mutationObservation: LibraryMutationPublication.Token?
    @ObservationIgnored private weak var observedMutationContext: ModelContext?

    /// Undo manager shared across sub-models (grid + importVM + core).
    var undoManager: ImageGalleryUndoManager

    /// Window-scoped tasks, monitors, and one-shot lifecycle guards.
    @ObservationIgnored let lifecycle = ContentLifecycleResources()

    /// Window-scoped sidebar history and programmatic-navigation guards.
    @ObservationIgnored let navigationSession = SidebarNavigationSession()

    /// Window-scoped transient presentation feedback.
    let feedbackState = WindowFeedbackState()

    /// Window-scoped original-file health state.
    let availabilityState = LibraryAvailabilityState()

    // MARK: - Core UI State

    var diskViewerURL: URL?
    /// Current sidebar selection restored from settings during startup.
    var sidebarSelection: SidebarSelection? = nil
    var filterState = FilterState()

    /// Sidebar column width persisted through settings.
    var sidebarColumnWidth: CGFloat {
        get { CGFloat(settings.sidebarColumnWidth) }
        set { settings.sidebarColumnWidth = Double(newValue) }
    }

    /// Detail column width persisted through settings.
    var detailColumnWidth: CGFloat {
        get { CGFloat(settings.detailColumnWidth) }
        set { settings.detailColumnWidth = Double(newValue) }
    }

    // MARK: - Submodel Bridges

    /// Sets sidebar selection for submodels without exposing direct field writes.
    func setSidebarSelection(_ selection: SidebarSelection?) {
        sidebarSelection = selection
    }

    /// Sets filter state for submodels without exposing direct field writes.
    func setFilterState(_ state: FilterState) {
        filterState = state
    }

    /// Read-only sidebar selection bridge for submodels.
    var currentSidebarSelection: SidebarSelection? {
        sidebarSelection
    }

    /// Read-only filter state bridge for submodels.
    var currentFilterState: FilterState {
        filterState
    }

    // MARK: - Error Handling

    /// Compatibility bridges keep existing view and action entry points stable.
    var toastQueue: [ToastInfo] {
        get { feedbackState.toastQueue }
        set { feedbackState.toastQueue = newValue }
    }
    var storageErrorMessage: String? {
        get { feedbackState.storageErrorMessage }
        set { feedbackState.storageErrorMessage = newValue }
    }
    /// IDs whose original file is missing or no longer readable. This is
    /// transient UI state so schema migrations are not needed for diagnostics.
    var unavailablePhotoIDs: Set<UUID> {
        get { availabilityState.unavailablePhotoIDs }
        set { availabilityState.unavailablePhotoIDs = newValue }
    }
    /// Fatal error alert state for the main window.
    /// @ObservationIgnored keeps alert binding state outside normal model broadcasting.
    var _fatalErrorBinding: FatalErrorBinding? {
        get { feedbackState.fatalErrorBinding }
        set { feedbackState.fatalErrorBinding = newValue }
    }

    // MARK: - Core Actions

    /// Toggles the current sort direction
    func toggleSortDirection() {
        grid.sortOption = grid.sortOption.toggledDirection
    }

    // MARK: - Init

    private struct OwnedModels {
        let undoManager: ImageGalleryUndoManager
        let grid: GridViewModel
        let importModel: ImportViewModel
    }

    private static func makeOwnedModels(
        settings: UserSettings,
        photoStorage: PhotoStorage
    ) -> OwnedModels {
        let undoManager = ImageGalleryUndoManager()
        return OwnedModels(
            undoManager: undoManager,
            grid: GridViewModel(
                settings: settings,
                undoManager: undoManager
            ),
            importModel: ImportViewModel(
                settings: settings,
                photoStorage: photoStorage
            )
        )
    }

    /// Creates shared settings/undo dependencies and supplies narrow submodel boundaries.
    init(
        settings: UserSettings? = nil,
        modelContext: ModelContext? = nil,
        photoStorage: PhotoStorage = .shared
    ) {
        let resolvedSettings = settings ?? UserSettings()
        let ownedModels = Self.makeOwnedModels(
            settings: resolvedSettings,
            photoStorage: photoStorage
        )

        self.settings = resolvedSettings
        self.photoStorage = photoStorage
        self.undoManager = ownedModels.undoManager
        self.modelContext = modelContext
        self.grid = ownedModels.grid
        self.importVM = ownedModels.importModel

        undoManager.onUndoTargetChanged = { [weak self] in
            guard let self, let toast = self.toastQueue.first, toast.usesEditHistory else { return }
            self.scheduleDismissToast(id: toast.id)
        }
        self.configureSubmodelCollaboration()
        self.observeLibraryMutations()
    }

    private func observeLibraryMutations() {
        guard let context = modelContext else {
            mutationObservation = nil
            observedMutationContext = nil
            return
        }
        guard observedMutationContext !== context || mutationObservation == nil else { return }
        if observedMutationContext?.container !== context.container {
            grid.removalTombstones.reset()
        }
        observedMutationContext = context
        mutationObservation = LibraryMutationPublication.observe(
            context,
            didPurge: { [weak self, weak context] purge in
                guard let self, let context, self.modelContext === context else { return }
                self.undoManager.invalidateHistory(for: purge.photoIDs)
                self.grid.reconcilePermanentRemoval(purge)
            },
            didPublish: { [weak self, weak context] in
                guard let self, let context, self.modelContext === context else { return }
                self.grid.refreshRelationSnapshots()
                self.grid.invalidatePhotoData()
            }
        )
    }
}
