//
//  ImageGalleryApp+MenuCommands.swift
//  ImageGallery
//
//  Helper views used by the app's command menus.

import SwiftUI

struct FocusedMainWindowCommandButton: View {
    @FocusedValue(\.mainWindowActions) private var actions

    let title: String
    let isEnabled: @MainActor (MainWindowFocusedActions) -> Bool
    let perform: @MainActor (MainWindowFocusedActions) -> Void

    init(
        title: String,
        isEnabled: @escaping @MainActor (MainWindowFocusedActions) -> Bool = { _ in true },
        perform: @escaping @MainActor (MainWindowFocusedActions) -> Void
    ) {
        self.title = title
        self.isEnabled = isEnabled
        self.perform = perform
    }

    var body: some View {
        Button(title) {
            if let actions {
                perform(actions)
            }
        }
        .disabled(commandDisabled)
    }

    private var commandDisabled: Bool {
        guard let actions else { return true }
        return !isEnabled(actions)
    }
}

/// File > Open Recent menu.
struct RecentPhotosMenu: View {
    @State private var store = RecentPhotosStore.shared
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Group {
            if store.urls.isEmpty {
                Text(Copy.noRecentFiles)
            } else {
                ForEach(Array(store.urls.enumerated()), id: \.element) { index, url in
                    Button {
                        actions?.openRecentPhoto(url)
                    } label: {
                        Text(Copy.recentFile(
                            index: index + 1,
                            filename: RecentPhotosStore.displayName(for: url)
                        ))
                    }
                    .disabled(actions == nil)
                }
                Divider()
                Menu(Copy.revealInFinder) {
                    ForEach(Array(store.urls.enumerated()), id: \.element) { index, url in
                        Button {
                            store.revealInFinder(url)
                        } label: {
                            Text(Copy.recentFile(
                                index: index + 1,
                                filename: RecentPhotosStore.displayName(for: url)
                            ))
                        }
                    }
                }
                Button(Copy.clearMenu) {
                    store.clear()
                }
            }
        }
    }
}

/// Previous/next photo commands.
struct NavigateMenuItems: View {
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Button(Copy.previousPhoto) {
            actions?.previousPhoto()
        }
        .keyboardShortcut("[", modifiers: .command)
        .disabled(actions?.canPreviousPhoto != true)
        Button(Copy.nextPhoto) {
            actions?.nextPhoto()
        }
        .keyboardShortcut("]", modifiers: .command)
        .disabled(actions?.canNextPhoto != true)
    }
}

struct AddToAlbumMenuItems: View {
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Menu {
            if let items = actions?.albumMenuItems, !items.isEmpty {
                ForEach(items) { item in
                    Button {
                        actions?.setAlbumMembership(item.id, item.membershipState != .all)
                    } label: {
                        switch item.membershipState {
                        case .none:
                            Label(item.name, systemImage: item.iconName)
                        case .some:
                            Label(item.name, systemImage: "minus")
                        case .all:
                            Label(item.name, systemImage: "checkmark")
                        }
                    }
                    .disabled(actions?.canAddToAlbum != true)
                }
            }
        } label: {
            Label(Copy.addToAlbum, systemImage: IconNames.folder)
        }
        .disabled(actions?.canAddToAlbum != true)
    }
}

/// Discoverable rating commands. These replace the root view's hidden shortcut
/// buttons and route through the same focused action used by the viewer.
struct RatingMenuItems: View {
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Menu(Copy.ratingCategory) {
            ForEach(RatingShortcuts.routes, id: \.rating) { route in
                Button(ratingTitle(route.rating)) {
                    actions?.setRating(route.rating)
                }
                .keyboardShortcut(route.key, modifiers: route.modifiers)
                .disabled(actions?.canSetRating != true)
            }
        }
        .disabled(actions?.canSetRating != true)
    }

    private func ratingTitle(_ rating: Int) -> String {
        rating == 0 ? Copy.clearRating : "\(rating)"
    }
}

/// Keeps the menu-bar favorite command in sync with the toolbar and context
/// menu: a fully favorited selection offers "Unfavorite" instead of a vague
/// toggle label.
struct FavoriteMenuItem: View {
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Button(actions?.favoriteActionTitle ?? Copy.contextMenuFavorite) {
            actions?.favoritePhotos()
        }
        // Unmodified F belongs to the Viewer's local handler. Registering it
        // at the scene menu layer steals a normal letter from search and note
        // fields before AppKit can insert it.
        .disabled(actions?.canFavorite != true)
    }
}
