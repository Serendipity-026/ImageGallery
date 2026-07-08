//
//  GridLayoutTests.swift
//  ImageGalleryTests
//
//  GridLayout 单元测试。
//  V6.462: 锁定 macOS Photos "所有照片" 风格 fixed-column grid:
//    - 满行 item 数稳定
//    - cell 等宽等高, 图片内容在 cell 内按比例渲染
//    - 末行靠左且不强行拉满
//

import Testing
import Foundation
import CoreGraphics
@testable import ImageGallery

private func makeItem(aspect: CGFloat, seed: Int = 0) -> PhotoGridItem {
    PhotoGridItem(
        id: UUID(uuidString: "00000000-0000-0000-0000-\(String(format: "%012d", seed))")!,
        aspectRatio: aspect,
        width: 0
    )
}

private func makeItems(count: Int, aspect: CGFloat) -> [PhotoGridItem] {
    (0..<count).map { makeItem(aspect: aspect, seed: $0) }
}

struct GridLayoutTests {
    @Test func emptyItemsReturnsNoRows() {
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        #expect(layout.computeRows(from: [PhotoGridItem]()).isEmpty)
    }

    @Test func fullRowsUseStableColumnCountAndFillAvailableWidth() {
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: makeItems(count: 6, aspect: 1.0))

        #expect(rows.count == 2)
        #expect(rows[0].items.count == 4)
        #expect(abs(rows[0].rowHeight - 244) < 0.01)
        #expect(abs(rows[0].items[0].width - 244) < 0.01)
        #expect(abs(rows[0].renderedWidth(spacing: 8) - 1000) < 0.01)
    }

    @Test func lastRowStaysLeftAlignedAndDoesNotStretch() {
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: makeItems(count: 6, aspect: 1.0))

        #expect(rows.count == 2)
        #expect(rows[1].items.count == 2)
        #expect(abs(rows[1].rowHeight - 244) < 0.01)
        #expect(rows[1].renderedWidth(spacing: 8) < 1000)
    }

    @Test func mixedAspectRatiosKeepSameCellWidth() {
        let items = [
            makeItem(aspect: 2.0, seed: 1),
            makeItem(aspect: 1.0, seed: 2),
            makeItem(aspect: 0.5, seed: 3),
            makeItem(aspect: 0.8, seed: 4),
        ]
        let layout = GridLayout(
            availableWidth: 900,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let row = layout.computeRows(from: items)[0]

        #expect(row.items.count == 4)
        #expect(abs(row.renderedWidth(spacing: 8) - 900) < 0.01)
        #expect(row.items.allSatisfy { abs($0.width - row.items[0].width) < 0.01 })
        #expect(row.items.map(\.aspectRatio) == items.map(\.aspectRatio))
    }

    @Test func wideLandscapeUsesSameCellAsOtherPhotos() {
        let layout = GridLayout(
            availableWidth: 600,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: [makeItem(aspect: 4.0, seed: 1)])

        #expect(rows.count == 1)
        #expect(rows[0].items.count == 1)
        #expect(abs(rows[0].items[0].width - 296) < 0.01)
        #expect(abs(rows[0].rowHeight - 296) < 0.01)
        #expect(rows[0].renderedWidth(spacing: 8) < 600)
    }

    @Test func listModeReturnsNoRowsDefensively() {
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .list
        )

        #expect(layout.computeRows(from: makeItems(count: 3, aspect: 1.0)).isEmpty)
    }

    @Test func rowIdIsFirstItemId() {
        let items = [
            makeItem(aspect: 1.0, seed: 10),
            makeItem(aspect: 1.0, seed: 20),
        ]
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: items)

        #expect(rows[0].id == items[0].id)
    }

    @Test func sameInputsProduceSameRows() {
        let items = [
            makeItem(aspect: 1.6, seed: 1),
            makeItem(aspect: 1.0, seed: 2),
            makeItem(aspect: 0.75, seed: 3),
            makeItem(aspect: 2.0, seed: 4),
        ]
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        #expect(layout.computeRows(from: items) == layout.computeRows(from: items))
    }
}
