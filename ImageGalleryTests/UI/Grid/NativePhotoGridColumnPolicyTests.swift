import AppKit
import CoreGraphics
import Testing
@testable import ImageGallery

struct NativePhotoGridColumnPolicyTests {
    @MainActor
    @Test func hiddenGridIgnoresTemporaryViewerWidths() {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: state)
        layout.updateGridMetrics(preferredCellWidth: 150, minimumCellWidth: 80,
            labelHeight: 27, spacing: 8, sectionInset: NativePhotoGridMetrics.sectionInset)
        layout.updateItemSize(forViewportWidth: 680)
        let original = layout.itemSize
        let columns = layout.resolvedColumnCount
        #expect(columns == 4)
        state.setViewerPresented(true)
        for width in [CGFloat(360), 220, 490, 680] {
            layout.updateItemSize(forViewportWidth: width)
            #expect(layout.resolvedColumnCount == columns)
        }
        state.setViewerPresented(false)
        layout.updateItemSize(forViewportWidth: 680)
        #expect(layout.itemSize == original)
        #expect(state.sidebarTransitionActive)
    }

    @MainActor
    @Test func compactInspectorCanvasCanInitializeWithLargeThumbnails() {
        let layout = NativePhotoGridFlowLayout()
        let state = NativePhotoGridLayoutState()
        layout.attach(state: state)
        layout.updateGridMetrics(preferredCellWidth: 240, minimumCellWidth: 70,
            labelHeight: 0, spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16))

        layout.updateItemSize(forViewportWidth: 20)
        #expect(state.columnCount == nil)
        layout.updateItemSize(forViewportWidth: LayoutMetrics.mainContentMinWidthWithInspector)
        #expect(layout.resolvedColumnCount == 1)
        #expect(layout.itemSize.width > 0)
        #expect(layout.itemSize.width < 240)
    }
    @Test func sidebarWidthChangesProduceContinuousCellSizes() throws {
        var policy = NativePhotoGridColumnPolicy()
        let firstResult = policy.resolve(availableWidth: 1200, preferredCellWidth: 200,
            minimumCellWidth: 70, spacing: 8, horizontalInsets: 32)
        let nextResult = policy.resolve(availableWidth: 1201, preferredCellWidth: 200,
            minimumCellWidth: 70, spacing: 8, horizontalInsets: 32)
        let first = try #require(firstResult)
        let next = try #require(nextResult)
        #expect(next.columnCount == first.columnCount)
        #expect(abs((next.cellWidth - first.cellWidth) - 0.2) < 0.001)
    }
    @MainActor
    @Test func sidebarTransitionKeepsColumnsAcrossExpansionThreshold() async throws {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: state)
        layout.updateGridMetrics(preferredCellWidth: 200, minimumCellWidth: 70,
            labelHeight: 0, spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16))
        layout.updateItemSize(forViewportWidth: 1200)
        let columns = layout.resolvedColumnCount
        state.beginSidebarTransition()
        for width in stride(from: 1200, through: 1450, by: 10) {
            layout.updateItemSize(forViewportWidth: CGFloat(width))
            #expect(layout.resolvedColumnCount == columns)
        }
        try await Task.sleep(nanoseconds: 450_000_000)
        #expect(!state.sidebarTransitionActive)
        layout.updateItemSize(forViewportWidth: 1450)
        #expect(layout.resolvedColumnCount == columns)
        layout.updateItemSize(forViewportWidth: 2000)
        let expanded = try #require(layout.resolvedColumnCount)
        let initial = try #require(columns)
        #expect(expanded > initial)
    }

    @MainActor
    @Test func sidebarLockEndsAfterLayoutSettles() async throws {
        let state = NativePhotoGridLayoutState()
        state.beginSidebarTransition()
        #expect(state.sidebarTransitionActive)
        try await Task.sleep(nanoseconds: 450_000_000)
        #expect(!state.sidebarTransitionActive)
    }
    @MainActor
    @Test func inspectorTransitionRebalancesOnlyAfterSettling() async throws {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        let grid = NativePhotoCollectionView(frame: NSRect(x: 0, y: 0, width: 220, height: 400))
        grid.collectionViewLayout = layout
        state.gridView = grid
        layout.attach(state: state)
        layout.updateGridMetrics(preferredCellWidth: 200, minimumCellWidth: 70,
            labelHeight: 0, spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16))
        layout.updateItemSize(forViewportWidth: 1_200)
        let originalColumns = layout.resolvedColumnCount
        state.beginSidebarTransition()
        layout.updateItemSize(forViewportWidth: 220)
        #expect(layout.resolvedColumnCount == originalColumns)

        try await Task.sleep(nanoseconds: 450_000_000)
        #expect(!state.sidebarTransitionActive)
        #expect(layout.resolvedColumnCount == 1)
        #expect(layout.itemSize.width >= 70)
    }
    @MainActor
    @Test func interruptedInspectorTransitionKeepsColumnsUntilFinalSizeSettles() async throws {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        let grid = NativePhotoCollectionView(frame: NSRect(x: 0, y: 0, width: 1_200, height: 400))
        grid.collectionViewLayout = layout
        state.gridView = grid
        layout.attach(state: state)
        layout.updateGridMetrics(preferredCellWidth: 200, minimumCellWidth: 70,
            labelHeight: 0, spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16))
        layout.updateItemSize(forViewportWidth: 1_200)
        let initialColumns = layout.resolvedColumnCount

        state.beginSidebarTransition()
        layout.updateItemSize(forViewportWidth: 220)
        try await Task.sleep(nanoseconds: 150_000_000)
        state.beginSidebarTransition()
        layout.updateItemSize(forViewportWidth: 1_200)
        try await Task.sleep(nanoseconds: 200_000_000)
        #expect(state.sidebarTransitionActive)
        #expect(layout.resolvedColumnCount == initialColumns)

        try await Task.sleep(nanoseconds: 250_000_000)
        #expect(!state.sidebarTransitionActive)
        #expect(layout.resolvedColumnCount == initialColumns)
    }
    @Test func allPresetSizesPreserveTargetAcrossEverySupportedSidebarWidth() {
        let sidebarWidths = [
            PhotosSidebarWidthPolicy.minimum,
            PhotosSidebarWidthPolicy.defaultIdeal,
            PhotosSidebarWidthPolicy.maximum,
        ]
        let spacingValues: [CGFloat] = [2, 8, 18]
        let hiddenSidebarDetailWidth = LayoutMetrics.mainContentMinWidth
            + PhotosSidebarWidthPolicy.maximum

        for preset in ThumbnailSizingPolicy.presetSizes.values.sorted() {
            for spacing in spacingValues {
                var policy = NativePhotoGridColumnPolicy()
                let minimumCellWidth = emergencyMinimumCellWidth(
                    for: preset,
                    spacing: spacing
                )
                let initial = policy.resolve(
                    availableWidth: hiddenSidebarDetailWidth,
                    preferredCellWidth: preset,
                    minimumCellWidth: minimumCellWidth,
                    spacing: spacing,
                    horizontalInsets: 32
                )
                let targetColumnCount = initial?.columnCount

                for sidebarWidth in sidebarWidths {
                    let sidebarShown = policy.resolve(
                        availableWidth: hiddenSidebarDetailWidth - sidebarWidth,
                        preferredCellWidth: preset,
                        minimumCellWidth: minimumCellWidth,
                        spacing: spacing,
                        horizontalInsets: 32
                    )
                    #expect(sidebarShown?.columnCount == targetColumnCount)
                    #expect(policy.columnCount == targetColumnCount)
                }

                let sidebarHiddenAgain = policy.resolve(
                    availableWidth: hiddenSidebarDetailWidth,
                    preferredCellWidth: preset,
                    minimumCellWidth: minimumCellWidth,
                    spacing: spacing,
                    horizontalInsets: 32
                )
                #expect(sidebarHiddenAgain?.columnCount == targetColumnCount)
            }
        }
    }

    @Test func sidebarWidthChangesKeepTheInitialColumnCount() {
        var policy = NativePhotoGridColumnPolicy()
        let initial = policy.resolve(
            availableWidth: 1_200,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )
        let sidebarExpanded = policy.resolve(
            availableWidth: 960,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )
        let sidebarCollapsed = policy.resolve(
            availableWidth: 1_260,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )

        #expect(initial?.columnCount == 5)
        #expect(sidebarExpanded?.columnCount == 5)
        #expect(sidebarCollapsed?.columnCount == 5)
        #expect(sidebarExpanded?.cellWidth ?? 0 < initial?.cellWidth ?? .greatestFiniteMagnitude)
    }

    @Test func fractionalWidthsAlwaysFitTheLockedColumnCount() {
        var policy = NativePhotoGridColumnPolicy()
        let spacing: CGFloat = 8
        let horizontalInsets: CGFloat = 32
        _ = policy.resolve(
            availableWidth: 1_201.3,
            preferredCellWidth: 200,
            minimumCellWidth: 1,
            spacing: spacing,
            horizontalInsets: horizontalInsets
        )

        for viewportWidth in stride(from: CGFloat(500.1), through: 1_500.9, by: 0.7) {
            let result = policy.resolve(
                availableWidth: viewportWidth,
                preferredCellWidth: 200,
                minimumCellWidth: 1,
                spacing: spacing,
                horizontalInsets: horizontalInsets
            )
            let count = result?.columnCount ?? 0
            let occupiedWidth = CGFloat(count) * (result?.cellWidth ?? 0)
                + CGFloat(max(0, count - 1)) * spacing
                + horizontalInsets

            #expect(count == policy.columnCount)
            #expect(occupiedWidth <= viewportWidth)
        }
    }

    @Test func extremelyNarrowViewportStillPreservesColumns() {
        var policy = NativePhotoGridColumnPolicy()
        _ = policy.resolve(
            availableWidth: 1_200,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )
        let narrow = policy.resolve(
            availableWidth: 420,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )
        let restored = policy.resolve(
            availableWidth: 1_200,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )

        #expect(narrow?.columnCount == 5)
        #expect(narrow?.cellWidth ?? 0 < 96)
        #expect(policy.columnCount == 5)
        #expect(restored?.columnCount == 5)
    }

    @Test func compactPresetKeepsColumnsWhenSidebarVisibilityChanges() {
        var policy = NativePhotoGridColumnPolicy()
        let sidebarHidden = policy.resolve(
            availableWidth: 1_280,
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            spacing: 8,
            horizontalInsets: 32
        )
        let sidebarShown = policy.resolve(
            availableWidth: 1_044,
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            spacing: 8,
            horizontalInsets: 32
        )

        #expect(sidebarHidden?.columnCount == 16)
        #expect(sidebarShown?.columnCount == 16)
        #expect(policy.columnCount == 16)
        #expect(sidebarShown?.cellWidth ?? 0 < sidebarHidden?.cellWidth ?? .greatestFiniteMagnitude)
    }

    @Test func compactPresetKeepsColumnsAtExtremeWidth() {
        var policy = NativePhotoGridColumnPolicy()
        _ = policy.resolve(
            availableWidth: 1_280,
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            spacing: 8,
            horizontalInsets: 32
        )
        let extremelyNarrow = policy.resolve(
            availableWidth: 420,
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            spacing: 8,
            horizontalInsets: 32
        )
        let restored = policy.resolve(
            availableWidth: 1_280,
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            spacing: 8,
            horizontalInsets: 32
        )

        #expect(extremelyNarrow?.columnCount == 16)
        #expect(policy.columnCount == 16)
        #expect(restored?.columnCount == 16)
    }

    @Test func changingThumbnailDensityResetsTheColumnDecision() {
        var policy = NativePhotoGridColumnPolicy()
        _ = policy.resolve(
            availableWidth: 1_200,
            preferredCellWidth: 200,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )
        policy.reset()
        let largerThumbnails = policy.resolve(
            availableWidth: 1_200,
            preferredCellWidth: 280,
            minimumCellWidth: 96,
            spacing: 8,
            horizontalInsets: 32
        )

        #expect(largerThumbnails?.columnCount == 4)
    }

    @Test func aspectFitGeometryTracksLandscapePhotoPixels() {
        let rect = NativePhotoContentGeometry.fittedRect(
            imageSize: CGSize(width: 400, height: 200),
            in: CGRect(x: 0, y: 0, width: 200, height: 200)
        )

        #expect(rect == CGRect(x: 0, y: 62, width: 200, height: 100))
    }

    @Test(arguments: [CGFloat(36), 68, 104, 108, 110, 142, 175, 207, 240])
    func mixedAspectRatiosKeepTheRatingBaselineAndHitAreas(width: CGFloat) {
        let canvas = CGRect(x: 0, y: 0, width: width, height: width)
        let row = NativePhotoContentGeometry.metadataFrames(imageFrame: canvas, showsRating: true).rating
        for ratio: CGFloat in [0.5, 1, 1.5, 2, 10] {
            let photo = NativePhotoContentGeometry.fittedRect(
                imageSize: CGSize(width: ratio, height: 1), in: canvas
            )
            #expect(photo.contains(CGPoint(x: canvas.midX, y: canvas.midY)))
            #expect(photo.maxY <= row.minY - 3)
            #expect(photo.midY - canvas.midY <= 12.001)
            if ratio > 1 { #expect(photo.midY > canvas.midY) }
        }
        let controls = NativePhotoContentGeometry.controlFrames(in: row)
        #expect(controls.compact == (width < 108))
        #expect(controls.label.union(controls.rating).midX == row.midX)
        #expect(row.contains(controls.label) && row.contains(controls.rating))
        #expect(controls.label.maxX <= controls.rating.minX)
        #expect(controls.rating.minX - controls.label.maxX <= 4)
        #expect(controls.rating.width >= 18 && controls.label.width == 18)
    }

    @MainActor
    @Test func reusedCellKeepsFilenameAndRatingsAlignedDuringResize() throws {
        let item = NativePhotoCollectionItem()
        _ = item.view
        item.isShowingPlaceholder = false
        for width: CGFloat in [175, 96, 110, 142, 207, 240] {
            item.thumbnailCanvasView.frame = CGRect(x: 0, y: 0, width: width, height: width)
            for size in [CGSize(width: 400, height: 200), CGSize(width: 200, height: 400)] {
                item.thumbnailView.image = NSImage(size: size)
                item.layoutPhotoContent()
                let firstStar = try #require(item.ratingButtons.first)
                #expect(firstStar.isHidden == (width < 108))
                #expect(item.ratingCompactButton.isHidden != firstStar.isHidden)
                let rating = firstStar.isHidden ? item.ratingCompactButton : firstStar
                #expect(rating.frame.minY == width + 3)
                #expect(item.colorLabelButton.frame.maxX <= rating.frame.minX)
                #expect(item.filenameLabel.frame.minY == rating.frame.maxY)
                #expect(item.hoverCaptionContainer.frame == item.thumbnailView.frame)
            }
        }
    }

    @Test func aspectFitGeometryTracksPortraitPhotoPixels() {
        let rect = NativePhotoContentGeometry.fittedRect(
            imageSize: CGSize(width: 200, height: 400),
            in: CGRect(x: 0, y: 0, width: 200, height: 200)
        )

        #expect(rect == CGRect(x: 50, y: 0, width: 100, height: 200))
    }

    @Test func aspectFitGeometryPreservesSquareAndFallsBackForInvalidMetadata() {
        let bounds = CGRect(x: 0, y: 0, width: 200, height: 200)

        #expect(NativePhotoContentGeometry.fittedRect(
            imageSize: CGSize(width: 300, height: 300),
            in: bounds
        ) == bounds)
        #expect(NativePhotoContentGeometry.fittedRect(
            imageSize: .zero,
            in: bounds
        ) == bounds)
    }

    @MainActor
    @Test func flowLayoutKeepsColumnsAndResizesItemsAcrossSidebarWidths() {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: state)
        layout.updateGridMetrics(
            preferredCellWidth: 200,
            minimumCellWidth: 70,
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )

        layout.updateItemSize(forViewportWidth: 1_200)
        let initialWidth = layout.itemSize.width
        #expect(layout.resolvedColumnCount == 5)

        layout.updateItemSize(forViewportWidth: 960)
        let sidebarShownWidth = layout.itemSize.width
        #expect(layout.resolvedColumnCount == 5)
        #expect(sidebarShownWidth < initialWidth)

        layout.updateItemSize(forViewportWidth: 1_260)
        #expect(layout.resolvedColumnCount == 5)
        #expect(layout.itemSize.width > initialWidth)
    }

    @MainActor
    @Test func compactFlowLayoutKeepsColumnsAcrossSidebarAndRebalancesAtExtremes() {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: state)
        layout.updateGridMetrics(
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )

        layout.updateItemSize(forViewportWidth: 1_280)
        #expect(layout.resolvedColumnCount == 16)
        #expect(state.columnCount == 16)

        // 侧边栏切换这种普通位移只压缩格子，列数不变。
        layout.updateItemSize(forViewportWidth: 1_044)
        #expect(layout.resolvedColumnCount == 16)
        #expect(state.columnCount == 16)
        #expect(layout.itemSize.width >= emergencyMinimumCellWidth(for: 70))

        // 420 pt 已经低于应急下限：继续保留 16 列会把格子压成十几点的碎片，
        // 所以此时必须重新平衡。这是策略文档里写明的下界，不是漂移。
        layout.updateItemSize(forViewportWidth: 420)
        #expect(layout.resolvedColumnCount == 5)
        #expect(state.columnCount == 5)
        #expect(layout.itemSize.width > 60, "重新平衡后格子应回到预设宽度量级，而不是碎片")

        // 拉回宽窗口后回到自然列数。
        layout.updateItemSize(forViewportWidth: 1_280)
        #expect(layout.resolvedColumnCount == 16)
        #expect(state.columnCount == 16)
    }

    @MainActor
    @Test func flowLayoutWrapsRowsAtTheResolvedColumnCountAcrossWidths() throws {
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: state)
        layout.updateGridMetrics(
            preferredCellWidth: 70,
            minimumCellWidth: emergencyMinimumCellWidth(for: 70),
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        layout.updateItemCount(100)
        layout.updateItemSize(forViewportWidth: 1_280)
        layout.prepare()

        let columns = try #require(layout.resolvedColumnCount)
        let initialLastFirstRow = try #require(
            layout.layoutAttributesForItem(
                at: IndexPath(item: columns - 1, section: 0)
            )
        )
        let initialFirstSecondRow = try #require(
            layout.layoutAttributesForItem(
                at: IndexPath(item: columns, section: 0)
            )
        )

        layout.updateItemSize(forViewportWidth: 700)
        layout.prepare()

        let resizedColumns = try #require(layout.resolvedColumnCount)
        // 700 pt 低于 16 列所需的应急下限，因此按策略重新平衡到自然列数，
        // 而不是把格子压成碎片。断言的是"换行跟随当前列数"这个契约。
        #expect(resizedColumns == 8)
        #expect(resizedColumns < columns)

        let resizedLastFirstRow = try #require(
            layout.layoutAttributesForItem(
                at: IndexPath(item: resizedColumns - 1, section: 0)
            )
        )
        let resizedFirstSecondRow = try #require(
            layout.layoutAttributesForItem(
                at: IndexPath(item: resizedColumns, section: 0)
            )
        )

        #expect(initialFirstSecondRow.frame.minY > initialLastFirstRow.frame.minY)
        #expect(resizedFirstSecondRow.frame.minY > resizedLastFirstRow.frame.minY)
    }

    @MainActor
    @Test func recreatedFlowLayoutRestoresWindowScopedColumnCount() {
        let state = NativePhotoGridLayoutState()
        let initialLayout = NativePhotoGridFlowLayout()
        initialLayout.attach(state: state)
        initialLayout.updateGridMetrics(
            preferredCellWidth: 200,
            minimumCellWidth: 70,
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        initialLayout.updateItemSize(forViewportWidth: 960)
        #expect(state.columnCount == 4)

        let recreatedLayout = NativePhotoGridFlowLayout()
        recreatedLayout.attach(state: state)
        recreatedLayout.updateGridMetrics(
            preferredCellWidth: 200,
            minimumCellWidth: 70,
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        // 1050 pt 把同一批 4 列格子拉到 248 pt，仍在预设的 1.25 倍扩张预算
        // 之内，因此重建后沿用窗口作用域的列数。再往上（如 1200 pt）会越过
        // 预算并合法地重新平衡，那是另一条策略，不在这里断言。
        recreatedLayout.updateItemSize(forViewportWidth: 1_050)

        #expect(recreatedLayout.resolvedColumnCount == 4)
        #expect(recreatedLayout.itemSize.width > initialLayout.itemSize.width)
    }
    @MainActor
    @Test func toolbarZoomResolvesToThePresetNaturalColumnCount() {
        // ⌘± owns the thumbnail size; the column count is derived from the
        // new preset's natural fit. Zooming must therefore land on the same
        // layout a fresh window at that preset would choose, and zooming
        // back must restore the original geometry exactly.
        let state = NativePhotoGridLayoutState()
        let layout = NativePhotoGridFlowLayout()
        layout.attach(state: state)
        layout.updateGridMetrics(
            preferredCellWidth: 200,
            minimumCellWidth: emergencyMinimumCellWidth(for: 200),
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        layout.updateItemSize(forViewportWidth: 1_000)
        let initialWidth = layout.itemSize.width
        #expect(layout.resolvedColumnCount == 4)

        // Zoom out one preset step (200 -> 110): the count must follow the
        // new preset's natural fit for the viewport, not stay near 4.
        layout.updateGridMetrics(
            preferredCellWidth: 110,
            minimumCellWidth: emergencyMinimumCellWidth(for: 110),
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        layout.updateItemSize(forViewportWidth: 1_000)

        #expect(layout.resolvedColumnCount == 8)
        #expect(layout.itemSize.width < initialWidth)

        // Zoom back in (110 -> 200): the original count and cell width
        // return, proving zoom owns the size while columns stay derived.
        layout.updateGridMetrics(
            preferredCellWidth: 200,
            minimumCellWidth: emergencyMinimumCellWidth(for: 200),
            labelHeight: 0,
            spacing: 8,
            sectionInset: NSEdgeInsets(top: 14, left: 16, bottom: 14, right: 16)
        )
        layout.updateItemSize(forViewportWidth: 1_000)

        #expect(layout.resolvedColumnCount == 4)
        #expect(abs(layout.itemSize.width - initialWidth) < 0.5)
    }

    private func emergencyMinimumCellWidth(
        for preferredCellWidth: CGFloat,
        spacing: CGFloat = 8,
        horizontalInsets: CGFloat = 32
    ) -> CGFloat {
        NativePhotoGridMetrics.emergencyMinimumCellWidth(
            preferredCellWidth: preferredCellWidth,
            spacing: spacing,
            horizontalInsets: horizontalInsets,
            minimumDetailWidth: LayoutMetrics.mainContentMinWidth,
            maximumSidebarWidth: PhotosSidebarWidthPolicy.maximum
        )
    }
}
