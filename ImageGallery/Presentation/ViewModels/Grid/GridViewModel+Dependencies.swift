//
//  GridViewModel+Dependencies.swift
//  ImageGallery
//
//  Explicit collaboration boundaries for grid state, actions, and services.
//

import SwiftData

extension GridViewModel {
    struct Dependencies {
        struct State {
            struct Library {
                let modelContext: @MainActor () -> ModelContext?

                static let disconnected = Library(modelContext: { nil })
            }

            struct Browsing {
                let sidebarSelection: @MainActor () -> SidebarSelection?
                let filterState: @MainActor () -> FilterState
                let viewMode: @MainActor () -> ViewMode

                static let disconnected = Browsing(
                    sidebarSelection: { nil },
                    filterState: { .empty },
                    viewMode: { .grid }
                )
            }

            struct ImportSession {
                let duplicateCheck: @MainActor () -> ImageImporter.DuplicateCheckResult?

                static let disconnected = ImportSession(duplicateCheck: { nil })
            }

            let library: Library
            let browsing: Browsing
            let importSession: ImportSession

            static let disconnected = State(
                library: .disconnected,
                browsing: .disconnected,
                importSession: .disconnected
            )
        }

        struct Actions {
            struct Navigation {
                let setSidebarSelection: @MainActor (SidebarSelection?) -> Void
                let recoverSidebarSelection: @MainActor (SidebarSelection) -> Void
                let setFilterState: @MainActor (FilterState) -> Void

                static let disconnected = Navigation(
                    setSidebarSelection: { _ in },
                    recoverSidebarSelection: { _ in },
                    setFilterState: { _ in }
                )
            }

            let navigation: Navigation
            let presentError: GalleryErrorSink
            let enqueueToast: ToastSink
            let enqueueToastAction: ToastActionSink

            static let disconnected = Actions(
                navigation: .disconnected,
                presentError: .disconnected,
                enqueueToast: .disconnected,
                enqueueToastAction: .disconnected
            )
        }

        struct Services {
            let recycleBinService: RecycleBinServiceFactory
            // Disconnected scenes must not initialize the default library.
            var photoStorage: PhotoStorage? = nil

            static let disconnected = Services(
                recycleBinService: .disconnected
            )
        }

        let state: State
        let actions: Actions
        let services: Services

        static let disconnected = Dependencies(
            state: .disconnected,
            actions: .disconnected,
            services: .disconnected
        )
    }
}
