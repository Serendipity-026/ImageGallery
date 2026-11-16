//
//  GridViewModelDirectionalMoveTests.swift
//  ImageGalleryTests
//
//  Window-level arrow keys must move the selection exactly like the native
//  grid does: Left/Right by one item, Up/Down by one full row, entering at the
//  first item when nothing is selected, and clamping at both edges.
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct GridViewModelDirectionalMoveTests {

    private static let isolatedDefaults: UserDefaults = FakeUserDefaults()

    private static func makeModel(photoCount: Int, columns: Int?) -> (ContentViewModel, [Photo], [Photo]) {
        let model = ContentViewModel(settings: UserSettings(defaults: isolatedDefaults))
        let photos = (0..<photoCount).map { index in
            Photo(
                filename: String(format: "move-%03d.jpg", index),
                fileURL: URL(fileURLWithPath: "/tmp/grid-move-\(index).jpg"),
                fileSize: 1_024,
                width: 800,
                height: 600
            )
        }
        model.grid.replaceAllPhotos(photos)
        model.grid.nativeGridLayoutState.columnCount = columns
        // Sort order is independent of this test, so anchor expectations on the
        // derived visible order instead of the insertion order.
        return (model, photos, model.grid.visiblePhotos)
    }

    @Test func firstArrowEntersAtTheFirstItem() {
        let (model, _, visible) = Self.makeModel(photoCount: 12, columns: 4)
        #expect(model.grid.selection.selectedPhotoID == nil)

        model.grid.moveSelection(.down)

        #expect(model.grid.selection.selectedPhotoID == visible[0].id)
    }

    @Test func verticalMovesStepByOneFullRow() {
        let (model, _, visible) = Self.makeModel(photoCount: 20, columns: 4)

        model.grid.moveSelection(.down)   // enter at 0
        model.grid.moveSelection(.down)   // 0 -> 4
        #expect(model.grid.selection.selectedPhotoID == visible[4].id)

        model.grid.moveSelection(.down)   // 4 -> 8
        #expect(model.grid.selection.selectedPhotoID == visible[8].id)

        model.grid.moveSelection(.up)     // 8 -> 4
        #expect(model.grid.selection.selectedPhotoID == visible[4].id)
    }

    @Test func horizontalMovesStepByOneItem() {
        let (model, _, visible) = Self.makeModel(photoCount: 12, columns: 4)

        model.grid.moveSelection(.right)  // enter at 0
        model.grid.moveSelection(.right)  // 0 -> 1
        #expect(model.grid.selection.selectedPhotoID == visible[1].id)

        model.grid.moveSelection(.left)   // 1 -> 0
        #expect(model.grid.selection.selectedPhotoID == visible[0].id)
    }

    @Test func movesClampInsteadOfWrapping() {
        let (model, _, visible) = Self.makeModel(photoCount: 6, columns: 4)

        model.grid.moveSelection(.right)  // enter at 0
        model.grid.moveSelection(.up)     // already at the first row
        #expect(model.grid.selection.selectedPhotoID == visible[0].id)

        // 6 张 4 列：0 → +4 落到 4，再 +4 越过末尾，夹到最后一项而不是回卷
        for _ in 0..<10 { model.grid.moveSelection(.down) }
        #expect(model.grid.selection.selectedPhotoID == visible[visible.count - 1].id)

        // 水平方向是逐项的 ±1，没有"到行首就换行"的特殊规则
        model.grid.moveSelection(.left)
        #expect(model.grid.selection.selectedPhotoID == visible[visible.count - 2].id)
        model.grid.moveSelection(.left)
        #expect(model.grid.selection.selectedPhotoID == visible[visible.count - 3].id)

        // 垂直越界夹到首行，随后继续左移夹在 0——都不会回卷到末尾
        model.grid.moveSelection(.up)
        model.grid.moveSelection(.left)
        #expect(model.grid.selection.selectedPhotoID == visible[0].id)
    }

    @Test func singleColumnLayoutDegradesToSequentialSteps() {
        let (model, _, visible) = Self.makeModel(photoCount: 6, columns: 1)

        model.grid.moveSelection(.down)   // enter at 0
        model.grid.moveSelection(.down)   // 0 -> 1 in a one-column grid
        #expect(model.grid.selection.selectedPhotoID == visible[1].id)
    }

    @Test func unresolvedColumnCountFallsBackToOne() {
        let (model, _, visible) = Self.makeModel(photoCount: 6, columns: nil)
        #expect(model.grid.gridColumnCount == 1)

        model.grid.moveSelection(.down)   // enter at 0
        model.grid.moveSelection(.down)
        #expect(model.grid.selection.selectedPhotoID == visible[1].id)
    }

    @Test func emptyLibraryIgnoresMovement() {
        let (model, _, _) = Self.makeModel(photoCount: 0, columns: 4)

        model.grid.moveSelection(.down)

        #expect(model.grid.selection.selectedPhotoID == nil)
    }
}
