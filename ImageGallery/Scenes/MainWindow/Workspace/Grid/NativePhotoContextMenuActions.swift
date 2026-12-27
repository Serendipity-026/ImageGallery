import Foundation

struct NativePhotoContextMenuAlbum: Equatable {
    typealias MembershipState = PhotoSelectionMembershipState

    let id: UUID
    let name: String
    let iconName: String
    let membershipState: MembershipState
}

struct NativePhotoContextMenuTag: Equatable {
    let id: UUID
    let name: String
    let membershipState: PhotoSelectionMembershipState
}

@MainActor
struct NativePhotoContextMenuActions {
    let albums: [NativePhotoContextMenuAlbum]
    let tags: [NativePhotoContextMenuTag]
    let batchScope: BatchRatingScope?

    func scope(for photo: Photo) -> BatchRatingScope? {
        selectionContainsPhoto(photo) ? batchScope : nil
    }

    func toggleStar(_ star: Int, on photo: Photo) {
        prepareSelection(photo)
        setSelectionRating(RatingChoice(current: commonSelectionRating(), star: star).next)
    }

    let prepareSelection: (Photo) -> Void
    /// A menu can be opened from a SwiftUI list row, where macOS
    /// does not update our model selection before building the menu. These
    /// lookups keep membership actions correct in that case while preserving
    /// the grid's existing multi-selection semantics.
    let selectionContainsPhoto: (Photo) -> Bool
    let photoIsInAlbum: (Photo, UUID) -> Bool
    let photoHasTag: (Photo, UUID) -> Bool
    let renamePhoto: (Photo) -> Void
    let commonSelectionRating: () -> Int?
    let commonSelectionColorLabel: () -> PhotoSelectionColorLabel
    let setSelectionRating: (Int) -> Void
    let setSelectionColorLabel: (String?) -> Void
    let rotateSelectionLeft: () -> Void
    let rotateSelectionRight: () -> Void
    let shareSelection: () -> Void
    let setSelectionAlbumMembership: (UUID, Bool) -> Void
    let setSelectionTagMembership: (UUID, Bool) -> Void
    let adjustCaptureDate: () -> Void
    let canSetSelectionAsAlbumCover: () -> Bool
    let setSelectionAsAlbumCover: (Photo) -> Void
    let showInfo: (Photo) -> Void
    let revealSelectionInFinder: () -> Void
    let isPhotoUnavailable: (Photo) -> Bool
    let relinkPhoto: (Photo) -> Void
    let deleteSelection: () -> Void

    init(
        albums: [NativePhotoContextMenuAlbum],
        tags: [NativePhotoContextMenuTag] = [],
        batchScope: BatchRatingScope? = nil,
        prepareSelection: @escaping (Photo) -> Void,
        selectionContainsPhoto: @escaping (Photo) -> Bool = { _ in false },
        photoIsInAlbum: @escaping (Photo, UUID) -> Bool = { _, _ in false },
        photoHasTag: @escaping (Photo, UUID) -> Bool = { _, _ in false },
        renamePhoto: @escaping (Photo) -> Void = { _ in },
        commonSelectionRating: @escaping () -> Int?,
        commonSelectionColorLabel: @escaping () -> PhotoSelectionColorLabel = { .mixed },
        setSelectionRating: @escaping (Int) -> Void,
        setSelectionColorLabel: @escaping (String?) -> Void = { _ in },
        rotateSelectionLeft: @escaping () -> Void,
        rotateSelectionRight: @escaping () -> Void,
        shareSelection: @escaping () -> Void,
        setSelectionAlbumMembership: @escaping (UUID, Bool) -> Void,
        setSelectionTagMembership: @escaping (UUID, Bool) -> Void = { _, _ in },
        adjustCaptureDate: @escaping () -> Void,
        canSetSelectionAsAlbumCover: @escaping () -> Bool = { false },
        setSelectionAsAlbumCover: @escaping (Photo) -> Void = { _ in },
        showInfo: @escaping (Photo) -> Void,
        revealSelectionInFinder: @escaping () -> Void,
        isPhotoUnavailable: @escaping (Photo) -> Bool = { _ in false },
        relinkPhoto: @escaping (Photo) -> Void = { _ in },
        deleteSelection: @escaping () -> Void
    ) {
        self.batchScope = batchScope
        self.albums = albums
        self.tags = tags
        self.prepareSelection = prepareSelection
        self.selectionContainsPhoto = selectionContainsPhoto
        self.photoIsInAlbum = photoIsInAlbum
        self.photoHasTag = photoHasTag
        self.renamePhoto = renamePhoto
        self.commonSelectionRating = commonSelectionRating
        self.commonSelectionColorLabel = commonSelectionColorLabel
        self.setSelectionRating = setSelectionRating
        self.setSelectionColorLabel = setSelectionColorLabel
        self.rotateSelectionLeft = rotateSelectionLeft
        self.rotateSelectionRight = rotateSelectionRight
        self.shareSelection = shareSelection
        self.setSelectionAlbumMembership = setSelectionAlbumMembership
        self.setSelectionTagMembership = setSelectionTagMembership
        self.adjustCaptureDate = adjustCaptureDate
        self.canSetSelectionAsAlbumCover = canSetSelectionAsAlbumCover
        self.setSelectionAsAlbumCover = setSelectionAsAlbumCover
        self.showInfo = showInfo
        self.revealSelectionInFinder = revealSelectionInFinder
        self.isPhotoUnavailable = isPhotoUnavailable
        self.relinkPhoto = relinkPhoto
        self.deleteSelection = deleteSelection
    }

    static let disabled = Self(
        albums: [],
        tags: [],
        prepareSelection: { _ in },
        selectionContainsPhoto: { _ in false },
        photoIsInAlbum: { _, _ in false },
        photoHasTag: { _, _ in false },
        commonSelectionRating: { nil },
        setSelectionRating: { _ in },
        rotateSelectionLeft: {},
        rotateSelectionRight: {},
        shareSelection: {},
        setSelectionAlbumMembership: { _, _ in },
        setSelectionTagMembership: { _, _ in },
        adjustCaptureDate: {},
        canSetSelectionAsAlbumCover: { false },
        setSelectionAsAlbumCover: { _ in },
        showInfo: { _ in },
        revealSelectionInFinder: {},
        isPhotoUnavailable: { _ in false },
        relinkPhoto: { _ in },
        deleteSelection: {}
    )
}
