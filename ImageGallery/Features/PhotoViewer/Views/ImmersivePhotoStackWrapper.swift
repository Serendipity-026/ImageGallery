//
//  ImmersivePhotoStackWrapper.swift
//  ImageGallery
//
//  NavigationStack wrapper that presents the large-photo viewer in the detail column.
//

import SwiftUI

struct ImmersivePhotoStackWrapper: View {
    @Binding var immersiveBinding: UUID?
    let snapshot: [Photo]
    let commandTokens: PhotoDetailCommandTokens

    // Local NavigationPath mirror of the external immersive photo binding.
    @State private var path: NavigationPath

    let onDismiss: () -> Void
    let onDelete: (Photo) -> Void
    let onError: (String) -> Void
    let onFavorite: (Photo) -> Void
    let onRating: (Photo, Int) -> Void

    init(
        immersiveBinding: Binding<UUID?>,
        snapshot: [Photo],
        commandTokens: PhotoDetailCommandTokens,
        onDismiss: @escaping () -> Void,
        onDelete: @escaping (Photo) -> Void,
        onError: @escaping (String) -> Void,
        onFavorite: @escaping (Photo) -> Void,
        onRating: @escaping (Photo, Int) -> Void
    ) {
        self._immersiveBinding = immersiveBinding
        self.snapshot = snapshot
        self.commandTokens = commandTokens
        self.onDismiss = onDismiss
        self.onDelete = onDelete
        self.onError = onError
        self.onFavorite = onFavorite
        self.onRating = onRating
        if let id = immersiveBinding.wrappedValue {
            self._path = State(initialValue: NavigationPath([id]))
        } else {
            self._path = State(initialValue: NavigationPath())
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            // swift6-mode-scan: ignore empty_view_struct Color.clear 在此纯用作 NavigationStack root
            Color.clear
                .navigationDestination(for: UUID.self) { photoID in
                    // ViewBuilder 不允许 explicit return, 用 if-let-photo 转 if snapshot.contains
                    // (PhotoDetailView 用 photoID, 不需 Photo 实例; snapshot 中无 photoID 时显 EmptyView)
                    if snapshot.contains(where: { $0.id == photoID }) {
                        PhotoDetailView(
                            photos: snapshot,
                            commandTokens: commandTokens,
                            currentIndex: Binding<Int>(
                                get: { snapshot.firstIndex(where: { $0.id == photoID }) ?? 0 },
                                set: { newValue in
                                    // currentIndex 改动时同步 NavigationPath.
                                    if let newPhoto = snapshot[safe: newValue] {
                                        // Keep the root's immersive ID aligned with the
                                        // photo actually displayed. Toolbar and menu
                                        // commands resolve their target from this ID.
                                        immersiveBinding = newPhoto.id
                                        path = NavigationPath([newPhoto.id])
                                    }
                                }
                            ),
                            onDismiss: {
                                path = NavigationPath()
                            },
                            onDelete: onDelete,
                            onError: onError,
                            onFavorite: onFavorite,
                            onRating: onRating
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
        // External push/pop writes into the local navigation path.
        .onChange(of: immersiveBinding) { _, newValue in
            if let id = newValue {
                path = NavigationPath([id])
            } else {
                path = NavigationPath()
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
