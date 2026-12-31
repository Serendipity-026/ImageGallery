import Foundation
import SwiftData
import os

struct ImageGalleryStartupState {
    let modelContainer: ModelContainer
    let settings: UserSettings
    let launchLanguage: Language
    let restoreReport: LibraryRestoreCoordinator.StartupReport?
}

enum ImageGalleryStartupCoordinator {
    static func rejectsInvalidTestIsolation(testRequested: Bool, reviewRequested: Bool, isolationValidated: Bool) -> Bool {
        (testRequested || reviewRequested) && !isolationValidated
    }

    static func prepare() -> ImageGalleryStartupState {
        AppRuntimeEnvironment.resetUnitTestUserDefaults()
        PerformanceMetricsRecorder.shared.beginStartup()
        guard !rejectsInvalidTestIsolation(
            testRequested: AppRuntimeEnvironment.isUITestLaunchRequested(),
            reviewRequested: AppRuntimeEnvironment.isIsolatedReviewLaunchRequested(),
            isolationValidated: AppRuntimeEnvironment.isUITesting()
        ) else {
            Logger.app.critical(
                "拒绝使用无效的 UI 测试存储配置，以保护默认图库: \(AppRuntimeEnvironment.uiTestConfigurationSummary(), privacy: .public)"
            )
            Darwin.exit(EXIT_FAILURE)
        }

        let persistentStartup = !AppRuntimeEnvironment.isUnitTesting()
        if persistentStartup {
            PersistentStoreBootstrap.acquireLibraryInstanceAccess()
            PersistentStoreBootstrap.resolveRestoreTransaction(commit: false)
        }
        let defaults = AppRuntimeEnvironment.userDefaults()
        var restoreReport = persistentStartup ? LibraryRestoreCoordinator.consumePendingRestore(
            libraryRoot: AppRuntimeEnvironment.libraryBackupRoot()
        ) : nil
        let container = PersistentStoreBootstrap.openCurrentStore()
        if persistentStartup {
            let applied = PersistentStoreBootstrap.resolveRestoreTransaction(commit: true)
            if restoreReport?.restored == true { restoreReport?.preferencesRestored = applied }
        }
        logRestoreReport(restoreReport)
        let settings = makeSettings(defaults: defaults)
        autoreleasepool { StartupMaintenanceService.runMigrations(in: container) }
        PerformanceMetricsRecorder.shared.startupMilestone("StartupThroughMigrations")

        if let request = AppRuntimeEnvironment.performanceFixtureRequest() {
            PerformanceFixtureLaunchHandler.runAndExit(
                request: request,
                modelContainer: container
            )
        }

        StartupMaintenanceService.recoverInterruptedOperations(
            in: container,
            storage: .shared
        )

        return ImageGalleryStartupState(
            modelContainer: container,
            settings: settings,
            launchLanguage: AppLanguageActivationPolicy.launchLanguage(from: settings),
            restoreReport: restoreReport
        )
    }

    private static func makeSettings(defaults: UserDefaults) -> UserSettings {
        let settings = UserSettings(defaults: defaults)
        if let language = AppRuntimeEnvironment.uiTestLanguageOverride() {
            settings.appLanguage = language
        }
        if let appearance = AppRuntimeEnvironment.uiTestAppearanceOverride() {
            settings.appAppearanceMode = appearance
        }
        return settings
    }

    private static func logRestoreReport(
        _ report: LibraryRestoreCoordinator.StartupReport?
    ) {
        guard let report else { return }
        if report.restored {
            Logger.app.info("\(report.message, privacy: .private)")
        } else {
            Logger.app.error("\(report.message, privacy: .private)")
        }
    }
}
