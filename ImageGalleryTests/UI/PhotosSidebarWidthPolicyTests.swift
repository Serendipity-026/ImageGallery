import CoreGraphics
import Foundation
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

    @Test func filterWidthHonorsBoundsAndPreservesCanvas() {
        #expect(FilterInspectorWidthPolicy.resolved(preferred: 500, workspaceWidth: 1400, sidebarWidth: 220) == 440)
        #expect(FilterInspectorWidthPolicy.resolved(preferred: 200, workspaceWidth: 1400, sidebarWidth: 220) == 300)
        #expect(FilterInspectorWidthPolicy.resolved(preferred: 440, workspaceWidth: 760, sidebarWidth: 220) == 320)
        #expect(FilterInspectorWidthPolicy.resolved(preferred: 440, workspaceWidth: 760, sidebarWidth: 0) == 440)
        #expect(FilterInspectorWidthPolicy.resolved(preferred: .nan, workspaceWidth: 0, sidebarWidth: 0) == 320)
    }

    @MainActor
    @Test func filterWidthPreferencePersistsAndResets() throws {
        let suite = "com.iridescent.ImageGallery.Tests.FilterWidth.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = UserSettings(defaults: defaults)
        settings.filterInspectorWidth = 400
        #expect(UserSettings(defaults: defaults).filterInspectorWidth == 400)
        settings.reset()
        #expect(UserSettings(defaults: defaults).filterInspectorWidth == 320)
    }
}

@MainActor
struct SidebarAlbumMovePolicyTests {
    @Test func preservesOrderAndRejectsDescendantsAndCycles() {
        let source = Folder(name: "Source")
        let child = Folder(name: "Child")
        let grandchild = Folder(name: "Grandchild")
        let first = Folder(name: "First")
        let second = Folder(name: "Second")
        let cycle = Folder(name: "Cycle")
        let other = Folder(name: "Other")
        child.parentID = source.id
        grandchild.parentID = child.id
        first.parentID = second.id
        cycle.parentID = other.id
        other.parentID = cycle.id
        let folders = [grandchild, first, source, child, cycle, second, other]
        let result = SidebarAlbumMovePolicy.destinations(for: source, in: folders)
        #expect(result.map(\.id) == [first.id, second.id])
        child.parentID = second.id
        let moved = SidebarAlbumMovePolicy.destinations(for: source, in: folders)
        #expect(moved.map(\.id) == [grandchild.id, first.id, child.id, second.id])
    }
}
