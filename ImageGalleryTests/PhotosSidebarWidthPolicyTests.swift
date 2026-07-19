import CoreGraphics
import Testing
@testable import ImageGallery

struct PhotosSidebarWidthPolicyTests {
    @Test func widthContractAllowsLongNamesWithoutSacrificingContentFloor() {
        #expect(PhotosSidebarWidthPolicy.minimum == 190)
        #expect(PhotosSidebarWidthPolicy.defaultIdeal == 220)
        #expect(PhotosSidebarWidthPolicy.maximum == 420)
        #expect(PhotosSidebarWidthPolicy.maximum > 300)
        #expect(LayoutMetrics.mainContentMinWidth == 500)
    }

    @Test func persistedWidthIsClampedToNativeColumnBounds() {
        #expect(PhotosSidebarWidthPolicy.clamp(120) == 190)
        #expect(PhotosSidebarWidthPolicy.clamp(320) == 320)
        #expect(PhotosSidebarWidthPolicy.clamp(500) == 420)
        #expect(PhotosSidebarWidthPolicy.clamp(.nan) == 220)
        #expect(PhotosSidebarWidthPolicy.clamp(.infinity) == 220)
    }

    @Test func onlyVisibleNativeColumnWidthsArePersisted() {
        #expect(!PhotosSidebarWidthPolicy.isPersistable(0))
        #expect(!PhotosSidebarWidthPolicy.isPersistable(189))
        #expect(PhotosSidebarWidthPolicy.isPersistable(190))
        #expect(PhotosSidebarWidthPolicy.isPersistable(420))
        #expect(!PhotosSidebarWidthPolicy.isPersistable(421))
        #expect(!PhotosSidebarWidthPolicy.isPersistable(.nan))
    }
}
