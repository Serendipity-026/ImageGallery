import Foundation

struct NativePhotoContextMenuAlbum: Equatable {
    let id: UUID
    let name: String
    let iconName: String
}

@MainActor
struct NativePhotoContextMenuActions {
    let albums: [NativePhotoContextMenuAlbum]
    let prepareSelection: (Photo) -> Void
    let isSelectionFavorited: () -> Bool
    let commonSelectionRating: () -> Int?
    let favoriteSelection: () -> Void
    let setSelectionRating: (Int) -> Void
    let rotateSelectionLeft: () -> Void
    let rotateSelectionRight: () -> Void
    let shareSelection: () -> Void
    let moveSelectionToAlbum: (UUID?) -> Void
    let showInfo: (Photo) -> Void
    let revealSelectionInFinder: () -> Void
    let deleteSelection: () -> Void

    static let disabled = Self(
        albums: [],
        prepareSelection: { _ in },
        isSelectionFavorited: { false },
        commonSelectionRating: { nil },
        favoriteSelection: {},
        setSelectionRating: { _ in },
        rotateSelectionLeft: {},
        rotateSelectionRight: {},
        shareSelection: {},
        moveSelectionToAlbum: { _ in },
        showInfo: { _ in },
        revealSelectionInFinder: {},
        deleteSelection: {}
    )
}
