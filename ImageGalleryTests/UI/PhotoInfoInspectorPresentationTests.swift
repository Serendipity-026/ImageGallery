import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import ImageGallery

@Suite("Native photo information inspector")
@MainActor
struct PhotoInfoInspectorPresentationTests {
    @Test func mediaChoicesBalanceWithoutOrphaningTheLastType() {
        for (width, expected) in [(266, 5), (265, 3), (212, 3), (157, 2), (103, 1)] {
            #expect(BalancedChoiceLayout.columns(
                count: 5, itemWidth: 50, available: CGFloat(width), spacing: 4
            ) == expected)
        }
        #expect(BalancedChoiceLayout.columns(count: 5, itemWidth: 80, available: .infinity, spacing: 4) == 5)
    }

    @Test func swatchesFitDefaultInspectorAndBalanceAtMinimumWidth() {
        for (width, expected) in [(PhotoInfoInspectorMetrics.idealWidth, 8), (PhotoInfoInspectorMetrics.minimumWidth, 4)] {
            let available = width - 2 * PhotosChromeRhythm.horizontalInset - PhotosChromeRhythm.inspectorLabelWidth - Spacing.sm
            #expect(BalancedChoiceLayout.columns(
                count: PhotoColorLabelPresentation.labels.count,
                itemWidth: LayoutMetrics.compactControlHeight, available: available, spacing: Spacing.xxs
            ) == expected)
        }
    }

    @Test func projectPathsDisambiguateNestedNamesAndHandleBrokenHierarchy() {
        let firstRoot = Folder(name: "工作")
        let secondRoot = Folder(name: "个人")
        let firstChild = Folder(name: "参考")
        let secondChild = Folder(name: "参考")
        firstChild.parentID = firstRoot.id
        secondChild.parentID = secondRoot.id
        let paths = InspectorProjectPaths(folders: [firstRoot, secondRoot, firstChild, secondChild])

        #expect(paths.path(for: firstRoot) == "工作")
        #expect(paths.path(for: firstChild) == "工作 / 参考")
        #expect(paths.path(for: secondChild) == "个人 / 参考")

        firstRoot.parentID = firstChild.id
        #expect(paths.path(for: firstChild) == "工作 / 参考")
        secondChild.parentID = UUID()
        #expect(paths.path(for: secondChild) == "参考")
    }

    @Test func pdfPageCountOnlyAppearsForTheLoadedDocument() {
        let first = URL(fileURLWithPath: "/tmp/first.pdf")
        let other = URL(fileURLWithPath: "/tmp/other.pdf")
        let position = PDFPagePosition(pageIndex: 0, pageCount: 3)
        #expect(PhotoInfoInspectorPresentation.pdfPageCount(currentURL: first, loadedURL: first, position: position) == 3)
        #expect(PhotoInfoInspectorPresentation.pdfPageCount(currentURL: other, loadedURL: first, position: position) == nil)
        #expect(PhotoInfoInspectorPresentation.pdfPageCount(currentURL: first, loadedURL: first, position: PDFPagePosition(pageIndex: 0, pageCount: 0)) == nil)
        #expect(PhotoInfoInspectorPresentation.pdfPageCount(currentURL: URL(fileURLWithPath: "/tmp/image.png"), loadedURL: first, position: position) == nil)
    }
    @Test func fileTypeMatchesTheListForDocumentsAndWebLinks() {
        #expect(MediaFileTypePresentation.name(for: URL(fileURLWithPath: "/tmp/report.pdf")) == "PDF")
        #expect(MediaFileTypePresentation.name(for: URL(fileURLWithPath: "/tmp/video.mp4")) == "MP4")
        #expect(MediaFileTypePresentation.name(for: URL(fileURLWithPath: "/tmp/page.webloc")) == LibraryMediaKind.webLink.sidebarTitle)
        #expect(MediaFileTypePresentation.name(for: URL(fileURLWithPath: "/tmp/no-extension")) == String(localized: "tableFileTypeUnknown", defaultValue: "未知文件类型"))
    }
    @Test func imageMeasurementsAreHiddenForNonVisualDocuments() {
        #expect(PhotoInfoInspectorPresentation.showsImageMeasurements(for: URL(fileURLWithPath: "/tmp/image.png")))
        #expect(!PhotoInfoInspectorPresentation.showsImageMeasurements(for: URL(fileURLWithPath: "/tmp/report.pdf")))
        #expect(!PhotoInfoInspectorPresentation.showsImageMeasurements(for: URL(fileURLWithPath: "/tmp/notes.md")))
        #expect(!PhotoInfoInspectorPresentation.showsImageMeasurements(for: URL(fileURLWithPath: "/tmp/page.webloc")))
    }

    @Test func metadataSnapshotRetainsDateProvenance() {
        let metadata = PhotoMetadata(photoID: UUID(), capturedAt: .now, captureDateSource: .fileCreation)
        let snapshot = PhotoMetadataSnapshot(metadata: metadata)
        #expect(snapshot.captureDateSource == .fileCreation)
        metadata.captureDateSource = .userEdited
        #expect(PhotoMetadataSnapshot(metadata: metadata) != snapshot)
    }
    @Test func dimensionsAreReducedToAspectRatio() {
        #expect(PhotoInfoInspectorLocation.aspectRatio(width: 1080, height: 1920) == "9:16")
        #expect(PhotoInfoInspectorLocation.aspectRatio(width: 3024, height: 4032) == "3:4")
        #expect(PhotoInfoInspectorLocation.aspectRatio(width: 0, height: 100) == "—")
    }

    @Test func batchInfoRequiresAtLeastTwoSelectedPhotos() {
        #expect(!BatchInfoPresentationPolicy.isAvailable(forSelectionCount: 0))
        #expect(!BatchInfoPresentationPolicy.isAvailable(forSelectionCount: 1))
        #expect(BatchInfoPresentationPolicy.isAvailable(forSelectionCount: 2))
    }

    @Test func inspectorFileLocationUsesThePhysicalParentFolder() {
        #expect(
            PhotoInfoInspectorLocation.folderName(
                for: URL(fileURLWithPath: "/Users/example/Pictures/album/photo.jpg")
            ) == "album"
        )
    }

    @Test func utilityInspectorPanelUsesACompactResizableWindowContract() {
        #expect(PhotoInfoInspectorMetrics.minimumWidth == 300)
        #expect(PhotoInfoInspectorMetrics.idealWidth == 320)
        #expect(PhotoInfoInspectorMetrics.maximumWidth == 440)
        #expect(PhotoInfoInspectorMetrics.panelMinimumHeight == 480)
        #expect(PhotoInfoInspectorMetrics.panelIdealHeight == 620)
        #expect(PhotoInfoInspectorMetrics.labelWidth == 72)
        #expect(PhotoInfoInspectorMetrics.rowSpacing == 8)
        #expect(PhotoInfoInspectorMetrics.sectionSpacing == 16)
        #expect(PhotoInfoInspectorMetrics.minimumWidth < PhotoInfoInspectorMetrics.idealWidth)
        #expect(PhotoInfoInspectorMetrics.idealWidth < PhotoInfoInspectorMetrics.maximumWidth)
    }

    @Test func inspectorUsesStandardSizedWindowControls() {
        let style = PhotoInfoInspectorPanelWindowStyle.styleMask

        #expect(style.contains(.titled))
        #expect(style.contains(.closable))
        #expect(style.contains(.miniaturizable))
        #expect(style.contains(.resizable))
        #expect(!style.contains(.utilityWindow))
    }

    @Test func panelPlacementPrefersTheRightThenLeftThenVisibleDisplayEdge() {
        let panelSize = CGSize(width: 320, height: 620)
        let visibleFrame = CGRect(x: 0, y: 0, width: 1_600, height: 1_000)

        let right = PhotoInfoInspectorPanelPlacement.origin(
            parentFrame: CGRect(x: 300, y: 100, width: 700, height: 800),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        #expect(right.x == 1_016)

        let left = PhotoInfoInspectorPanelPlacement.origin(
            parentFrame: CGRect(x: 600, y: 100, width: 900, height: 800),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        #expect(left.x == 264)

        let constrained = PhotoInfoInspectorPanelPlacement.origin(
            parentFrame: CGRect(x: 0, y: 100, width: 1_600, height: 800),
            panelSize: panelSize,
            visibleFrame: visibleFrame
        )
        #expect(constrained.x == 1_280)
    }

    @Test func rememberedPanelFrameIsClampedToTheCurrentDisplay() {
        let restored = PhotoInfoInspectorPanelPlacement.clampedFrame(
            CGRect(x: 1_500, y: -40, width: 900, height: 280),
            visibleFrame: CGRect(x: 0, y: 0, width: 1_600, height: 1_000),
            minimumSize: CGSize(width: 300, height: 480),
            maximumSize: CGSize(width: 440, height: CGFloat.greatestFiniteMagnitude)
        )

        #expect(restored == CGRect(x: 1_160, y: 0, width: 440, height: 480))
    }

    @Test func rememberedPanelFrameShrinksWhenTheCurrentDisplayIsSmaller() {
        let restored = PhotoInfoInspectorPanelPlacement.clampedFrame(
            CGRect(x: -80, y: -40, width: 500, height: 1_200),
            visibleFrame: CGRect(x: 0, y: 0, width: 800, height: 500),
            minimumSize: CGSize(width: 300, height: 480),
            maximumSize: CGSize(width: 440, height: CGFloat.greatestFiniteMagnitude)
        )

        #expect(restored == CGRect(x: 0, y: 0, width: 440, height: 500))
    }

    @Test func panelFrameStoreRoundTripsWindowGeometry() {
        let suiteName = "ImageGalleryTests.PhotoInfoInspectorPanelFrameStore"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("A test-only defaults suite should be available")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let frame = CGRect(x: 120, y: 240, width: 360, height: 680)
        PhotoInfoInspectorPanelFrameStore.save(frame, defaults: defaults)

        #expect(PhotoInfoInspectorPanelFrameStore.load(defaults: defaults) == frame)
    }

    @Test func viewerFocusesTheDetailWithoutChangingTheLibrarySidebarPreference() {
        #expect(
            ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .library,
                librarySidebarShown: true,
                viewerSidebarPresented: false
            )
        )
        #expect(
            !ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .library,
                librarySidebarShown: false,
                viewerSidebarPresented: false
            )
        )
        #expect(
            !ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .viewer,
                librarySidebarShown: true,
                viewerSidebarPresented: false
            )
        )
        #expect(
            ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .viewer,
                librarySidebarShown: false,
                viewerSidebarPresented: true
            )
        )
        #expect(
            !ViewerSidebarPresentationPolicy.persistsVisibilityChanges(
                contentMode: .viewer
            )
        )
        #expect(
            ViewerSidebarPresentationPolicy.persistsVisibilityChanges(
                contentMode: .library
            )
        )
    }

    @Test func toggleAndExplicitOpenShareOnePresentationState() {
        let viewModel = PhotoDetailViewModel(photos: [])

        #expect(!viewModel.isInspectorOpen)
        viewModel.toggleInspector()
        #expect(viewModel.isInspectorOpen)
        viewModel.toggleInspector()
        #expect(!viewModel.isInspectorOpen)
        viewModel.openInspector()
        #expect(viewModel.isInspectorOpen)
    }

    @Test func photoNavigationKeepsTheInspectorOpen() {
        let photos = (0..<2).map { index in
            Photo(
                filename: "\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/np405-\(index).jpg"),
                fileSize: 1,
                width: 100,
                height: 100
            )
        }
        let viewModel = PhotoDetailViewModel(photos: photos)
        viewModel.openInspector()

        viewModel.currentIndex = 1
        viewModel.handlePhotoChanged()

        #expect(viewModel.isInspectorOpen)
        #expect(viewModel.currentPhotoID == photos[1].id)
    }
}
