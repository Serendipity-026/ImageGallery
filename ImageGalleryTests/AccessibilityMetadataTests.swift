import Testing
@testable import ImageGallery

@MainActor
struct AccessibilityMetadataTests {
    @Test func selectedPhotoLabelIncludesFilenameRatingAndState() {
        let label = Copy.accessibilityPhotoLabel("IMG_1001.jpg", rating: 4, selected: true)

        #expect(label.contains("IMG_1001.jpg"))
        #expect(label.contains("4"))
        #expect(label.contains(Copy.accessibilitySelected))
    }

    @Test func gridCountValueCommunicatesDisplayedItems() {
        let value = Copy.a11yGridPhotoCount(12)

        #expect(value.contains("12"))
    }
}
