import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct LibraryMaintenanceConfirmationTests {
    @Test func cancellingRestoreDoesNotStartValidation() throws {
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let coordinator = LibraryMaintenanceCoordinator(
            settings: UserSettings(defaults: FakeUserDefaults()), modelContainer: container
        )
        let package = URL(fileURLWithPath: "/nonexistent/test.imagegallerybackup")
        coordinator.requestRestoreConfirmation(for: package)
        #expect(coordinator.pendingRestoreURL == package)
        #expect(coordinator.restoreTask == nil)
        #expect(coordinator.restoreProgress == nil)

        coordinator.cancelRestoreConfirmation()
        coordinator.confirmRestore()
        #expect(coordinator.pendingRestoreURL == nil)
        #expect(coordinator.restoreTask == nil)
        #expect(coordinator.restoreProgress == nil)
    }
}
