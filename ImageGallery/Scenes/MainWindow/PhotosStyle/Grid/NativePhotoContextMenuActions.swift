import Foundation

struct NativePhotoContextMenuAlbum: Equatable {
    enum MembershipState: Equatable {
        case none
        case some
        case all
    }

    let id: UUID
    let name: String
    let iconName: String
    let membershipState: MembershipState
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
    let setSelectionAlbumMembership: (UUID, Bool) -> Void
    let adjustCaptureDate: () -> Void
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
        setSelectionAlbumMembership: { _, _ in },
        adjustCaptureDate: {},
        showInfo: { _ in },
        revealSelectionInFinder: {},
        deleteSelection: {}
    )
}
