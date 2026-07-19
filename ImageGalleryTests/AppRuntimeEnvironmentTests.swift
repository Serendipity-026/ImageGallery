import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@Suite(.serialized)
struct AppRuntimeEnvironmentTests {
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
