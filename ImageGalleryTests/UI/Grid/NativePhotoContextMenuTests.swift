import AppKit
import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct NativePhotoContextMenuTests {
    @Test func recycledCellHandsHoverToTheNextCellWithoutAnExit() {
        let grid = NativePhotoCollectionView()
        let first = NativePhotoCollectionItemView()
        let second = NativePhotoCollectionItemView()
        var firstActive = false
        var secondActive = false
        first.onHoverChanged = { firstActive = $0 }
        second.onHoverChanged = { secondActive = $0 }
        grid.updateHover(for: first, inside: true)
        #expect(firstActive)
        grid.updateHover(for: second, inside: true)
        #expect(!firstActive && secondActive)
        grid.updateHover(for: first, inside: false)
        #expect(secondActive)
        grid.updateHover(for: second, inside: false)
        #expect(!secondActive)
    }

    @Test func collectionItemExposesItsContextMenuFromRootAndThumbnailCanvas() throws {
        let (item, _) = makeItem(actions: actions())
        let rootView = try #require(item.view as? NativePhotoCollectionItemView)
        let canvas = try #require(rootView.subviews.compactMap { $0 as? NativePhotoThumbnailCanvasView }.first)
        let event = try #require(contextMenuEvent())

        let rootMenu = try #require(rootView.menu(for: event))
        let thumbnailMenu = try #require(canvas.menu(for: event))
        #expect(rootMenu.items.contains { $0.title == Copy.Navigation.contextMenuOpen })
        #expect(thumbnailMenu.items.contains { $0.title == Copy.Navigation.contextMenuOpen })
    }

    @Test func thumbnailCanvasRoutesContextMenuFromItsImageSubtree() throws {
        let canvas = NativePhotoThumbnailCanvasView(frame: NSRect(x: 0, y: 0, width: 120, height: 120))
        let imageView = NSImageView(frame: canvas.bounds)
        canvas.addSubview(imageView)

        let expectedMenu = NSMenu(title: "Photo")
        canvas.menuProvider = { expectedMenu }

        #expect(canvas.hitTest(NSPoint(x: 60, y: 60)) === canvas)
        let event = try #require(contextMenuEvent(location: NSPoint(x: 60, y: 60)))
        #expect(canvas.menu(for: event) === expectedMenu)
    }

    private func contextMenuEvent(location: NSPoint = .zero) -> NSEvent? {
        NSEvent.mouseEvent(
            with: .rightMouseDown,
            location: location,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1
        )
    }

    @Test func mixedRatingsCanBeClearedWithoutIndicatingACommonStar() throws {
        let (_, first) = makeItem(actions: actions())
        let (_, second) = makeItem(actions: actions())
        let selection = [first, second]
        for value in [0, 3, 5] {
            second.rating = value
            let common = BatchRatingScope.commonRating(selection)
            #expect(common == (value == 0 ? 0 : nil))
            let (item, _) = makeItem(actions: actions(commonSelectionRating: { common }))
            let menu = try #require(item.makeContextMenu())
            let ratings = try #require(menu.item(withTitle: Copy.Navigation.ratingCategory)?.submenu)
            #expect(ratings.items.allSatisfy { $0.state == .off })
            #expect(ratings.items.last?.isEnabled == (value != 0))
        }
        first.rating = 5
        #expect(BatchRatingScope.commonRating(selection) == 5)
    }

    @Test func menuContainsNativePhotoActionsAndReflectsCurrentState() throws {
        let albumID = UUID()
        var preparedPhotoID: UUID?
        let (item, photo) = makeItem(
            actions: actions(
                albums: [.init(id: albumID, name: "旅行", iconName: "folder", membershipState: .all)],
                prepareSelection: { preparedPhotoID = $0.id },
                commonSelectionRating: { 3 }
            )
        )

        let menu = try #require(item.makeContextMenu())
        #expect(preparedPhotoID == photo.id)
        #expect(menu.items.map(\.title).contains(Copy.Navigation.contextMenuOpen))
        #expect(!menu.items.map(\.title).contains("取消收藏"))
        #expect(!menu.items.map(\.title).contains("收藏"))
        #expect(menu.items.map(\.title).contains(Copy.Navigation.contextMenuRotateSubmenu))
        #expect(menu.items.map(\.title).contains(Copy.Navigation.contextMenuShare))
        #expect(menu.items.map(\.title).contains(Copy.Navigation.addToAlbum))
        #expect(menu.items.map(\.title).contains(Copy.Detail.adjustCaptureDate))
        #expect(menu.items.map(\.title).contains(Copy.Navigation.contextMenuShowInfo))
        #expect(menu.items.map(\.title).contains(Copy.Navigation.revealInFinder))
        #expect(menu.items.map(\.title).contains(Copy.Navigation.delete))

        let ratingMenu = try #require(menu.items.first(where: { $0.title == Copy.Navigation.ratingCategory })?.submenu)
        #expect(ratingMenu.items.filter { !$0.isSeparatorItem }.map(\.tag) == [1, 2, 3, 4, 5, 0])
        #expect(ratingMenu.items.dropLast().last?.isSeparatorItem == true)
        #expect(ratingMenu.items.last?.title == Copy.Accessibility.toolbarRatingClear)
        #expect(ratingMenu.items.first(where: { $0.tag == 3 })?.state == .on)

        let albumMenu = try #require(menu.items.first(where: { $0.title == Copy.Navigation.addToAlbum })?.submenu)
        let travelItem = try #require(albumMenu.items.first(where: { $0.title == "旅行" }))
        #expect(travelItem.state == .on)
    }

    @Test func menuItemsDispatchThroughSharedActionClosures() throws {
        let albumID = UUID()
        var events: [String] = []
        let (item, _) = makeItem(actions: actions(
            albums: [.init(id: albumID, name: "旅行", iconName: "folder", membershipState: .none)],
            setSelectionRating: { events.append("rating:\($0)") },
            rotateSelectionLeft: { events.append("left") },
            shareSelection: { events.append("share") },
            setSelectionAlbumMembership: { events.append("album:\($0.uuidString):\($1)") },
            adjustCaptureDate: { events.append("date") },
            showInfo: { _ in events.append("info") },
            revealSelectionInFinder: { events.append("finder") },
            deleteSelection: { events.append("delete") }
        ))
        let menu = try #require(item.makeContextMenu())

        perform(menu.items.first { $0.title == Copy.Navigation.ratingCategory }?.submenu?.items.first { $0.tag == 4 })
        perform(menu.items.first { $0.title == Copy.Navigation.contextMenuRotateSubmenu }?.submenu?.items.first)
        perform(menu.items.first { $0.title == Copy.Navigation.contextMenuShare })
        perform(menu.items.first { $0.title == Copy.Navigation.addToAlbum }?.submenu?.items.first { $0.title == "旅行" })
        perform(menu.items.first { $0.title == Copy.Detail.adjustCaptureDate })
        perform(menu.items.first { $0.title == Copy.Navigation.contextMenuShowInfo })
        perform(menu.items.first { $0.title == Copy.Navigation.revealInFinder })
        perform(menu.items.first { $0.title == Copy.Navigation.delete })

        #expect(events == [
            "rating:4", "left", "share", "album:\(albumID.uuidString):true", "date", "info", "finder", "delete",
        ])
    }

    @Test func colorLabelMenuReflectsSelectionAndDispatchesToggle() throws {
        var values: [String?] = []
        let (item, _) = makeItem(actions: actions(
            commonSelectionColorLabel: { .shared("red") },
            setSelectionColorLabel: { values.append($0) }
        ))
        let menu = try #require(item.makeContextMenu())
        let colorMenu = try #require(menu.items.first(where: {
            $0.title == String(localized: "colorLabel", defaultValue: "色标")
        })?.submenu)
        let red = try #require(colorMenu.items.first(where: { ($0.representedObject as? String) == "red" }))
        let blue = try #require(colorMenu.items.first(where: { ($0.representedObject as? String) == "blue" }))
        #expect(colorMenu.items.count == 8)
        #expect(red.state == .on)
        #expect(blue.state == .off)
        #expect(red.attributedTitle?.attribute(.attachment, at: 0, effectiveRange: nil) is NSTextAttachment)
        perform(red)
        perform(blue)
        #expect(values.count == 2)
        #expect(values[0] == nil)
        #expect(values[1] == "blue")
    }

    @Test func colorLabelSelectionDistinguishesNoneFromMixed() {
        #expect(PhotoSelectionColorLabel.from([]) == .mixed)
        #expect(PhotoSelectionColorLabel.from([nil, nil]) == .shared(nil))
        #expect(PhotoSelectionColorLabel.from(["red", nil]) == .mixed)
        #expect(PhotoSelectionColorLabel.from(["red", "red"]) == .shared("red"))
        #expect(PhotoSelectionColorLabel.mixed.selecting("red") == "red")
        #expect(PhotoSelectionColorLabel.shared("red").selecting("red") == nil)
    }

    private func perform(_ menuItem: NSMenuItem?) {
        guard let menuItem, let action = menuItem.action else { return }
        NSApp.sendAction(action, to: menuItem.target, from: menuItem)
    }

    private func makeItem(actions: NativePhotoContextMenuActions) -> (NativePhotoCollectionItem, Photo) {
        let photo = Photo(
            filename: "NP-503.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/NP-503.jpg"),
            fileSize: 1,
            width: 1200,
            height: 800
        )
        let item = NativePhotoCollectionItem()
        item.loadView()
        item.viewDidLoad()
        item.apply(
            photo: photo,
            configuration: .init(
                cornerRadius: 8,
                showFilename: true,
                showKindBadges: true,
                showImageKindBadges: false,
                thumbnailCacheQuality: .defaultValue,
                thumbnailRefreshToken: 0,
                isUnavailable: false,
                contextMenuActions: actions,
                onOpen: { _ in },
                onRelink: { _ in }
            )
        )
        return (item, photo)
    }

    private func actions(
        albums: [NativePhotoContextMenuAlbum] = [],
        prepareSelection: @escaping (Photo) -> Void = { _ in },
        commonSelectionRating: @escaping () -> Int? = { nil },
        commonSelectionColorLabel: @escaping () -> PhotoSelectionColorLabel = { .mixed },
        setSelectionRating: @escaping (Int) -> Void = { _ in },
        setSelectionColorLabel: @escaping (String?) -> Void = { _ in },
        rotateSelectionLeft: @escaping () -> Void = {},
        rotateSelectionRight: @escaping () -> Void = {},
        shareSelection: @escaping () -> Void = {},
        setSelectionAlbumMembership: @escaping (UUID, Bool) -> Void = { _, _ in },
        adjustCaptureDate: @escaping () -> Void = {},
        showInfo: @escaping (Photo) -> Void = { _ in },
        revealSelectionInFinder: @escaping () -> Void = {},
        deleteSelection: @escaping () -> Void = {}
    ) -> NativePhotoContextMenuActions {
        .init(
            albums: albums,
            prepareSelection: prepareSelection,
            commonSelectionRating: commonSelectionRating,
            commonSelectionColorLabel: commonSelectionColorLabel,
            setSelectionRating: setSelectionRating,
            setSelectionColorLabel: setSelectionColorLabel,
            rotateSelectionLeft: rotateSelectionLeft,
            rotateSelectionRight: rotateSelectionRight,
            shareSelection: shareSelection,
            setSelectionAlbumMembership: setSelectionAlbumMembership,
            adjustCaptureDate: adjustCaptureDate,
            showInfo: showInfo,
            revealSelectionInFinder: revealSelectionInFinder,
            deleteSelection: deleteSelection
        )
    }
}
