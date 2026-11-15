//
//  ContentViewModel+GridCollaboration.swift
//  ImageGallery
//
//  Main-window bindings supplied to the grid submodel.
//

extension ContentViewModel {
    func configureGridCollaboration() {
        grid.dependencies = GridViewModel.Dependencies(
            state: .init(
                library: .init(
                    modelContext: { [weak self] in self?.modelContext }
                ),
                browsing: .init(
                    sidebarSelection: { [weak self] in self?.currentSidebarSelection },
                    filterState: { [weak self] in self?.currentFilterState ?? .empty },
                    viewMode: { [weak self] in self?.viewMode ?? .grid }
                ),
                importSession: .init(
                    duplicateCheck: { [weak self] in self?.importVM.importDuplicateCheck }
                )
            ),
            actions: .init(
                navigation: .init(
                    setSidebarSelection: { [weak self] selection in
                        self?.setSidebarSelection(selection)
                    },
                    recoverSidebarSelection: { [weak self] selection in
                        guard let self else { return }
                        self.navigationSession.isNavigating = true
                        self.setSidebarSelection(selection)
                        self.navigationSession.isNavigating = false
                    },
                    setFilterState: { [weak self] state in
                        self?.setFilterState(state)
                    }
                ),
                presentError: GalleryErrorSink { [weak self] error in
                    self?.present(error)
                },
                enqueueToast: ToastSink { [weak self] message, type, duration, undoAction, coalescingKey in
                    self?.enqueueToast(
                        message,
                        type: type,
                        duration: duration,
                        undoAction: undoAction,
                        coalescingKey: coalescingKey
                    )
                },
                enqueueToastAction: ToastActionSink { [weak self] message, type, duration, action in
                    self?.enqueueToast(
                        message,
                        type: type,
                        duration: duration,
                        action: action
                    )
                }
            ),
            services: .init(
                recycleBinService: RecycleBinServiceFactory { [weak self] operation in
                    self?.makeRecycleBinService(operation: operation)
                },
                photoStorage: photoStorage
            )
        )
    }
}
