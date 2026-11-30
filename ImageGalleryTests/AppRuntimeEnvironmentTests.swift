import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@Suite(.serialized)
struct AppRuntimeEnvironmentTests {
    @Test func testStorageCleanupRequiresExplicitManualReviewOptIn() {
        #expect(AppRuntimeEnvironment.shouldRemoveTestStorageOnTermination(isUITesting: true, isAutomatedTest: true, isReview: true, preserveRequested: true))
        #expect(AppRuntimeEnvironment.shouldRemoveTestStorageOnTermination(isUITesting: true, isAutomatedTest: false, isReview: true, preserveRequested: false))
        #expect(!AppRuntimeEnvironment.shouldRemoveTestStorageOnTermination(isUITesting: true, isAutomatedTest: false, isReview: true, preserveRequested: true))
        #expect(!AppRuntimeEnvironment.shouldRemoveTestStorageOnTermination(isUITesting: false, isAutomatedTest: false, isReview: true, preserveRequested: true))
    }
    @Test func invalidRequestedIsolationIsAlwaysRejected() {
        #expect(ImageGalleryStartupCoordinator.rejectsInvalidTestIsolation(testRequested: true, reviewRequested: false, isolationValidated: false))
        #expect(ImageGalleryStartupCoordinator.rejectsInvalidTestIsolation(testRequested: false, reviewRequested: true, isolationValidated: false))
        #expect(!ImageGalleryStartupCoordinator.rejectsInvalidTestIsolation(testRequested: true, reviewRequested: false, isolationValidated: true))
        #expect(!ImageGalleryStartupCoordinator.rejectsInvalidTestIsolation(testRequested: false, reviewRequested: false, isolationValidated: false))
    }
    @Test func unitTestHostUsesIsolatedRuntime() throws {
        #expect(AppRuntimeEnvironment.isUnitTesting())
        #expect(AppRuntimeEnvironment.isTesting())
        #expect(!AppRuntimeEnvironment.isUITesting())
        #expect(!AppRuntimeEnvironment.shouldRunStartupRecovery())
        #expect(!AppRuntimeEnvironment.shouldRunMainWindowStartupEffects())

        let configuration = AppRuntimeEnvironment.modelConfiguration()
        #expect(configuration.isStoredInMemoryOnly)
        #expect(configuration.name == "ImageGalleryUnitTestHost")

        let defaults = AppRuntimeEnvironment.userDefaults()
        #expect(defaults !== UserDefaults.standard)

        let key = "AppRuntimeEnvironmentTests.\(UUID().uuidString)"
        defer { defaults.removeObject(forKey: key) }
        defaults.set(true, forKey: key)
        #expect(defaults.bool(forKey: key))
        #expect(UserDefaults.standard.object(forKey: key) == nil)
    }
}
