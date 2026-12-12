import Foundation

/// Hosted tests read bundled fixtures without requesting access to the checkout.
enum TestPaths {
    private final class FixtureBundle {}

    static var tinyVideo: URL? {
        Bundle(for: FixtureBundle.self).url(forResource: "tiny-video", withExtension: "mp4")
    }
}
