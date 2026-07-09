//
//  GridLayoutTests.swift
//  ImageGalleryTests
//
//  GridLayout 单元测试。
//  锁定 fixed-column photo grid：
//  每行固定列数、cell 尺寸一致、最后一行左对齐且不拉伸。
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

    @Test func regularRowsUseSameColumnCount() {
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: makeItems(count: 6, aspect: 1.0))

        #expect(rows.count == 2)
        #expect(rows[0].items.count == 4)
        #expect(rows[1].items.count == 2)
        #expect(rows[0].items.allSatisfy { abs($0.width - 200) < 0.01 })
        #expect(rows[1].items.allSatisfy { abs($0.width - 200) < 0.01 })
        #expect(rows[0].renderedWidth(spacing: 8) < 1000)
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
        #expect(abs(rows[1].rowHeight - 200) < 0.01)
        #expect(abs(rows[1].items[0].width - 200) < 0.01)
        #expect(rows[1].renderedWidth(spacing: 8) < 1000)
    }

    @Test func mixedAspectRatiosDoNotChangeColumnCount() {
        let items = [
            makeItem(aspect: 2.0, seed: 1),
            makeItem(aspect: 1.0, seed: 2),
            makeItem(aspect: 0.5, seed: 3),
            makeItem(aspect: 1.5, seed: 4),
        ]
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: items)

        #expect(rows.count == 1)
        #expect(rows[0].items.count == 4)
        #expect(rows[0].items.allSatisfy { abs($0.width - 200) < 0.01 })
        for item in rows[0].items {
            #expect(item.aspectRatio > 0)
        }
    }

    @Test func wideLandscapeStillUsesFixedCellWidth() {
        let layout = GridLayout(
            availableWidth: 600,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: [makeItem(aspect: 4.0, seed: 1)])

        #expect(rows.count == 1)
        #expect(rows[0].items.count == 1)
        #expect(abs(rows[0].items[0].width - 200) < 0.01)
        #expect(abs(rows[0].rowHeight - 200) < 0.01)
    }

    @Test func invalidAspectRatioFallsBackToSquare() {
        let layout = GridLayout(
            availableWidth: 500,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )
        let rows = layout.computeRows(from: [
            makeItem(aspect: 0, seed: 1),
            makeItem(aspect: .infinity, seed: 2),
        ])

        #expect(rows.count == 1)
        #expect(rows[0].items.allSatisfy { $0.aspectRatio == 1 })
        #expect(rows[0].items.allSatisfy { abs($0.width - 200) < 0.01 })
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
