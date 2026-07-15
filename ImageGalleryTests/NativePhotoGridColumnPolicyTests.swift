import CoreGraphics
import Testing
@testable import ImageGallery

struct NativePhotoGridColumnPolicyTests {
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

    @Test func onlyExtremelyNarrowViewportReducesColumns() {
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

        #expect(narrow?.columnCount == 3)
        #expect(narrow?.cellWidth ?? 0 >= 96)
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
}
