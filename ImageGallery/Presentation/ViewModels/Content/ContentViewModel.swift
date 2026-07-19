//
//  ContentViewModel.swift
//  ImageGallery
//
//  Main-window content state for core navigation, settings, imports, grid coordination,
//  toasts, and persistent error presentation.

import Foundation
import SwiftUI
import SwiftData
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

    /// SwiftData context injected at init when available, and refreshed by the view task.
    @ObservationIgnored var modelContext: ModelContext? = nil

    /// 跨子模型共享 undo manager (grid + importVM + core 都能用)
    var undoManager = ImageGalleryUndoManager()

    /// Guards the test-only launch fixture import when SwiftUI re-evaluates startup modifiers.
    @ObservationIgnored var hasStartedUITestAutoImport = false

    /// Directory events are advisory; `refreshExternalFileAvailability()` always
    /// verifies files before publishing state. It is deliberately not observable.
    @ObservationIgnored var fileMonitor: PhotoLibraryFileMonitor?
    @ObservationIgnored var fileAvailabilityTask: Task<Void, Never>?

    // MARK: - Core UI State

    /// Current sidebar selection restored from settings during startup.
    var sidebarSelection: SidebarSelection? = nil
    // Sidebar back/forward stacks mirror browser-style navigation through library sections.
    @ObservationIgnored var backStack: [SidebarSelection?] = []
    @ObservationIgnored var forwardStack: [SidebarSelection?] = []
    // Suppresses history pushes while goBack/goForward mutate sidebarSelection.
    @ObservationIgnored var isNavigating: Bool = false
    // SwiftUI delivers sidebarSelection onChange after the launch restore call
    // returns, so a synchronous isNavigating flag cannot suppress that update.
    @ObservationIgnored var pendingLaunchRestoredSelection: SidebarSelection? = nil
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

    /// Toast queue shown by the main window.
    var toastQueue: [ToastInfo] = []
    var toastTask: Task<Void, Never>? = nil
    /// Persistent storage error banner text.
    var storageErrorMessage: String? = nil
    /// IDs whose original file is missing or no longer readable. This is
    /// transient UI state so schema migrations are not needed for diagnostics.
    var unavailablePhotoIDs: Set<UUID> = []
    /// Fatal error alert state for the main window.
    /// @ObservationIgnored keeps alert binding state outside normal model broadcasting.
    var _fatalErrorBinding: FatalErrorBinding? = nil

    // MARK: - Core Actions

    /// 切换当前排序方向
    func toggleSortDirection() {
        grid.sortOption = grid.sortOption.toggledDirection
    }

    /// Wires submodel toast callbacks into the core toast queue.
    func wireToastHandler(_ forward: @escaping (String, ToastView.ToastType, ToastInfo.Duration, (() -> Void)?) -> Void) {
        self.grid.enqueueToastHandler = forward
        self.importVM.enqueueToastHandler = forward
    }

    // MARK: - Init

    /// Creates shared settings/undo dependencies and wires grid/import submodels back to core.
    init(settings: UserSettings? = nil, modelContext: ModelContext? = nil) {
        let s = settings ?? UserSettings()
        let um = ImageGalleryUndoManager()
        self.settings = s
        self.undoManager = um
        self.modelContext = modelContext
        // GridViewModel 共享 settings + undoManager (同实例)——用本地 um 而非 self.undoManager
        // 避免 init order trap (self.grid 赋值时 self 未完整初始化)
        self.grid = GridViewModel(settings: s, undoManager: um)
        self.importVM = ImportViewModel(settings: s)
        // weak back-ref (避免 retain cycle — ContentViewModel 持 grid/importVM strong, 它们持 core weak)
        self.grid.core = self
        self.importVM.core = self
        // Submodel toasts flow through the core queue.
        self.wireToastHandler { [weak self] message, type, duration, undoAction in
            guard let self else { return }
            self.enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
        }
    }
}
