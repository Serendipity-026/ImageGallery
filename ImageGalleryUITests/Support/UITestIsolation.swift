import XCTest

/// One run owns exactly one root and preference domain, including relaunches.
/// The app validates and creates the root. The runner never deletes app data.
struct UITestIsolation {
    @MainActor
    let root: URL
    @MainActor
    let suite: String

    init() {
        let identifier = UUID().uuidString
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        let user = home.range(of: "/Library/Containers/").map { String(home[..<$0.lowerBound]) } ?? home
        root = URL(fileURLWithPath: user, isDirectory: true)
            .appendingPathComponent("Library/Application Support/ImageGallery/UITestRuns", isDirectory: true)
            .appendingPathComponent(identifier, isDirectory: true)
        suite = "com.iridescent.ImageGallery.UITests." + identifier
    }

    @MainActor
    func configure(_ app: XCUIApplication) {
        app.launchEnvironment["IMAGEGALLERY_UI_TEST"] = "1"
        app.launchArguments += [
            "-ApplePersistenceIgnoreState", "YES",
            "-uitest-storage-root", root.path,
            "-uitest-defaults-suite", suite
        ]
    }

    @MainActor
    func clearDefaults() {
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
    }
}
