import Testing

@testable import ImageGallery

@MainActor
struct AccessibilityMetadataTests {
    @Test func selectedPhotoLabelIncludesFilenameRatingAndState() {
        let label = Copy.Accessibility.accessibilityPhotoLabel("IMG_1001.jpg", rating: 4, selected: true)

        #expect(label.contains("IMG_1001.jpg"))
        #expect(label.contains("4"))
        #expect(label.contains(TestCopy.string("accessibilitySelectedSuffix")))
    }

    @Test func gridCountValueCommunicatesDisplayedItems() {
        let value = Copy.Accessibility.a11yGridPhotoCount(12)

        #expect(value.contains("12"))
    }

    @Test func viewerChangeAnnouncementIncludesFilenameAndPosition() {
        let value = Copy.Accessibility.a11yViewerPhotoChanged("IMG_1002.jpg", current: 2, total: 9)

        #expect(value.contains("IMG_1002.jpg"))
        #expect(value.contains("2"))
        #expect(value.contains("9"))
    }

    @Test func healthResultAnnouncementIncludesIssueCount() {
        let value = Copy.Accessibility.a11yLibraryHealthIssuesFound(4)

        #expect(value.contains("4"))
    }
}
