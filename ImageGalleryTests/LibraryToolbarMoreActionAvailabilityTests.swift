import Testing
@testable import ImageGallery

@MainActor
struct LibraryToolbarMoreActionAvailabilityTests {
    @Test func mergeDuplicatesAppearsOnlyInTheDuplicatesContext() {
        #expect(!LibraryToolbarMoreActionAvailability.shouldShowMergeDuplicates(inDuplicatesMode: false))
        #expect(LibraryToolbarMoreActionAvailability.shouldShowMergeDuplicates(inDuplicatesMode: true))
    }
}
