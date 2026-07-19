//
//  ImmersivePhotoStackWrapper.swift
//  ImageGallery
//
//  NavigationStack wrapper that presents the large-photo viewer in the detail column.
//

import SwiftUI

struct ImmersivePhotoStackWrapper: View {
    private enum Route: Hashable {
        case viewer
    }

    @Binding var immersiveBinding: UUID?
    let snapshot: [Photo]
    let commandTokens: PhotoDetailCommandTokens
    @Binding var isInspectorPresented: Bool

    // The route represents one stable viewer session. Photo-to-photo changes
    // update immersiveBinding without replacing the destination, preserving
    // inspector, transition, loading, and other session-local state.
    @State private var path: NavigationPath

    let onDismiss: () -> Void
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void
    let onUpdateNote: (Photo, String) -> Bool

    init(
        immersiveBinding: Binding<UUID?>,
        snapshot: [Photo],
        commandTokens: PhotoDetailCommandTokens,
        isInspectorPresented: Binding<Bool>,
        onDismiss: @escaping () -> Void,
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void,
        onUpdateNote: @escaping (Photo, String) -> Bool
    ) {
        self._immersiveBinding = immersiveBinding
        self.snapshot = snapshot
        self.commandTokens = commandTokens
        self._isInspectorPresented = isInspectorPresented
        self.onDismiss = onDismiss
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onDelete = onDelete
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        self.onUpdateNote = onUpdateNote
        if immersiveBinding.wrappedValue != nil {
            self._path = State(initialValue: NavigationPath([Route.viewer]))
        } else {
            self._path = State(initialValue: NavigationPath())
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            // swift6-mode-scan: ignore empty_view_struct Color.clear 在此纯用作 NavigationStack root
            Color.clear
                .navigationDestination(for: Route.self) { _ in
                    if let photoID = immersiveBinding,
                       snapshot.contains(where: { $0.id == photoID }) {
                        PhotoDetailView(
                            photos: snapshot,
                            commandTokens: commandTokens,
                            isInspectorPresented: $isInspectorPresented,
                            currentIndex: Binding<Int>(
                                get: { snapshot.firstIndex(where: { $0.id == photoID }) ?? 0 },
                                set: { newValue in
                                    if let newPhoto = snapshot[safe: newValue] {
                                        immersiveBinding = newPhoto.id
                                    }
                                }
                            ),
                            onPrevious: onPrevious,
                            onNext: onNext,
                            onDismiss: {
                                path = NavigationPath()
                            },
                            onDelete: onDelete,
                            onError: onError,
                            onFavorite: onFavorite,
                            onRating: onRating,
                            onUpdateNote: onUpdateNote
                        )
                    } else {
                        // Missing photos immediately pop the viewer and clear the binding.
                        Color.clear.task {
                            path = NavigationPath()
                            onDismiss()
                        }
                    }
                }
        }
        // External entry/exit writes the stable viewer route. Changing only
        // the active photo ID intentionally leaves the route untouched.
        .onChange(of: immersiveBinding) { _, newValue in
            if newValue != nil, path.isEmpty {
                path = NavigationPath([Route.viewer])
            } else {
                if newValue == nil {
                    path = NavigationPath()
                }
            }
        }
        // Internal pop writes back to the external binding.
        .onChange(of: path) { _, newPath in
            if newPath.isEmpty {
                // path 为空或不含 UUID → 同步外部 binding
                if immersiveBinding != nil {
                    immersiveBinding = nil
                    onDismiss()
                }
            }
        }
    }
}

extension Array {
    fileprivate subscript(safe index: Int) -> Element? {
        guard index >= 0, index < count else { return nil }
        return self[index]
    }
}
