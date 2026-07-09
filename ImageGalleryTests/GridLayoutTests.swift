//
//  GridLayoutTests.swift
//  ImageGalleryTests
//
//  GridLayout 单元测试。
//  V6.470: 锁定 justified photo grid
//    - cell 按原始比例显示
//    - 普通行铺满
//    - 末行靠左且不强行拉满
//
//  V6.463 (修真): 修真ImageGalleryTests/GridLayoutTests.swift
//
//  GridLayout 单元测试。
//  V6.463: 锁定 macOS Photos 风格 fixed-column photo grid
//    - 列数 = floor((availableWidth + spacing) / (rowHeight + spacing))
//    - cellSize = (availableWidth - (cols - 1) * spacing) / cols
//    - 每行 cell 数量稳定 (= columns), 末行 cell 数量 <= columns
//    - 所有 cell 等宽等高 (= cellSize, 不论原始 aspectRatio)
//    - 镜像 macOS Photos.app "所有照片" 真版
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

    @Test func regularRowsFillAvailableWidth() {
        // V6.463: fixed-column, availableWidth=1000, rowHeight=200, spacing=8
        //   columns = floor((1000+8)/(200+8)) = floor(4.85) = 4
        //   cellSize = (1000 - 3*8)/4 = 244
        //   6 张图: row0 (4 张) + row1 (2 张, 末行靠左)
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
        // 所有 cellSize 一致 (= 244)
        #expect(abs(rows[0].items[0].width - 244) < 0.01)
        #expect(abs(rows[1].items[0].width - 244) < 0.01)
        // 行高 = cellSize (等高)
        #expect(abs(rows[0].rowHeight - 244) < 0.01)
        #expect(abs(rows[1].rowHeight - 244) < 0.01)
        // 实际渲染宽度 (4 张 + 3 spacing): row0 满, row1 短
        #expect(abs(rows[0].renderedWidth(spacing: 8) - 1000) < 0.01)
        #expect(rows[1].renderedWidth(spacing: 8) < 1000)
    }

    @Test func lastRowStaysLeftAlignedAndDoesNotStretch() {
        // V6.463: 末行 cell 数量 <= columns, 仍用 cellSize (不满也不补)
        //   Photos 真版: 末行靠左 (左对齐, 空白处透明, 不拉伸)
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: makeItems(count: 6, aspect: 1.0))

        #expect(rows.count == 2)
        #expect(rows[1].items.count == 2)
        // 末行 cell 仍按 cellSize 渲染, 不拉伸填满
        #expect(abs(rows[1].rowHeight - 244) < 0.01)
        #expect(rows[1].renderedWidth(spacing: 8) < 1000)
    }

    @Test func cellCountPerRowIsStableAcrossRows() {
        // V6.463: 每行 cell 数量稳定, 不论 row 实际装几张图
        //   验证: 大量 photos → 每行 cell 数量 = columns (除末行外)
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        // columns = 4 (V6.463 fixed-column)
        let rows = layout.computeRows(from: makeItems(count: 12, aspect: 1.0))

        #expect(rows.count == 3)
        #expect(rows[0].items.count == 4)
        #expect(rows[1].items.count == 4)
        #expect(rows[2].items.count == 4)  // 12 张 4x4 完整 3 行
    }

    @Test func mixedAspectRatiossAllCellsSameSize() {
        // V6.463: fixed-column 不再按 aspectRatio 拉伸
        //   所有 cell 等宽等高 (= cellSize)
        //   aspectRatio 在 cell 内 .fit 渲染时影响 fill 比例, 不影响 cellSize
        let items = [
            makeItem(aspect: 2.0, seed: 1),
            makeItem(aspect: 1.0, seed: 2),
            makeItem(aspect: 0.5, seed: 3),
            makeItem(aspect: 0.8, seed: 4),
        ]
        let layout = GridLayout(
            availableWidth: 1000,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: items)

        // columns = floor((1000+8)/208) = 4, 4 张恰好 1 行
        #expect(rows.count == 1)
        #expect(rows[0].items.count == 4)
        // 所有 cell 同一 width (= cellSize = 244), 不受 aspect 影响
        let widths = Set(rows[0].items.map { Int($0.width) })
        #expect(widths.count == 1)
        #expect(abs(rows[0].items[0].width - 244) < 0.01)
    }

    @Test func wideLandscapeCanFormAFullWidthRow() {
        // V6.463: 超宽图 (aspect=4.0) 在 fixed-column 不再独占一行
        //   仍按 columns 排, cellSize 一致
        let layout = GridLayout(
            availableWidth: 600,
            rowHeight: 200,
            cellSpacing: 8,
            layoutMode: .squareFit
        )

        let rows = layout.computeRows(from: [makeItem(aspect: 4.0, seed: 1)])

        // columns = floor((600+8)/(200+8)) = 2
        // 1 张图: row0 (1 张) — columns = 2, 末行靠左
        #expect(rows.count == 1)
        #expect(rows[0].items.count == 1)
        // cellSize = (600 - 8)/2 = 296 (columns=2 推算)
        #expect(abs(rows[0].items[0].width - 296) < 0.01)
        // 行高 = cellSize
        #expect(abs(rows[0].rowHeight - 296) < 0.01)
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
