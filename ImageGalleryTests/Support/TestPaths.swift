import Foundation

/// Shared repository and fixture locations for the unit-test target.
///
/// Test files are grouped into layer folders, so paths must not be derived by
/// walking a fixed number of parents from one specific file. Resolve from the
/// repository marker instead.
enum TestPaths {
    static var repositoryRoot: URL {
        var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while url.path != "/" {
            if FileManager.default.fileExists(
                atPath: url.appendingPathComponent("ImageGallery.xcodeproj").path
            ) {
                return url
            }
            url.deleteLastPathComponent()
        }
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    }

    static var fixtures: URL {
        repositoryRoot.appendingPathComponent("ImageGalleryTests/Fixtures", isDirectory: true)
    }
}
