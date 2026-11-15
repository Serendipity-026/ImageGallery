import SwiftUI
import Testing
@testable import ImageGallery

@Suite("Viewer toolbar actions")
@MainActor
struct ViewerToolbarActionsTests {
    @Test func routesEveryActionThroughPhotoDetailCommandTokens() {
        var tokens = PhotoDetailCommandTokens()
        var dismissed = 0
        var shared = 0
        var rotatedLeft = 0
        var rotatedRight = 0
        var addedAlbumID: UUID?
        let album = Folder(name: "Review")
        let binding = Binding(
            get: { tokens },
            set: { tokens = $0 }
        )
        let actions = ViewerToolbarActions.make(
            commandTokens: binding,
            dismiss: { dismissed += 1 },
            share: { shared += 1 },
            rotateLeft: { rotatedLeft += 1 },
            rotateRight: { rotatedRight += 1 },
            addToAlbum: { addedAlbumID = $0.id }
        )

        actions.dismiss()
        actions.share()
        actions.favorite()
        actions.rotateLeft()
        actions.rotateRight()
        actions.setRating(4)
        actions.revealInFinder()
        actions.zoomIn()
        actions.zoomOut()
        actions.resetZoom()
        actions.actualSize()
        actions.toggleInspector()
        actions.addToAlbum(album)

        #expect(dismissed == 1)
        #expect(shared == 1)
        #expect(rotatedLeft == 1)
        #expect(rotatedRight == 1)
        #expect(tokens.favorite == 1)
        #expect(tokens.rating == 1)
        #expect(tokens.ratingValue == 4)
        #expect(tokens.revealInFinder == 1)
        #expect(tokens.zoomIn == 1)
        #expect(tokens.zoomOut == 1)
        #expect(tokens.resetZoom == 1)
        #expect(tokens.actualSize == 1)
        #expect(tokens.toggleInspector == 1)
        #expect(addedAlbumID == album.id)
    }

    @Test func contextKeepsCurrentToolbarState() {
        #expect(ViewerToolbarContext(
            isFavorite: true,
            rating: 4,
            isInspectorPresented: true,
            isFilmstripVisible: true
        ) == ViewerToolbarContext(
            isFavorite: true,
            rating: 4,
            isInspectorPresented: true,
            isFilmstripVisible: true
        ))
        #expect(ViewerToolbarContext(
            isFavorite: false,
            rating: 0,
            isInspectorPresented: false,
            isFilmstripVisible: false
        ) != ViewerToolbarContext(
            isFavorite: true,
            rating: 0,
            isInspectorPresented: false,
            isFilmstripVisible: false
        ))
    }
}
