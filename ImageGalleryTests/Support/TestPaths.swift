import Foundation

/// Hosted tests read bundled fixtures without requesting access to the checkout.
enum TestPaths {
    private final class FixtureBundle {}

    static var featureGuide: URL? {
        Bundle(for: FixtureBundle.self).url(forResource: "feature-guide.md", withExtension: "txt")
    }

    static var viewerRecording: URL? {
        Bundle(for: FixtureBundle.self).url(forResource: "viewer-recording", withExtension: "mp4")
    }

    static var tinyVideo: URL? {
        Bundle(for: FixtureBundle.self).url(forResource: "tiny-video", withExtension: "mp4")
    }

    static var silentWave: Data {
        // 800 mono PCM samples at 8 kHz, little endian 16-bit silence.
        var data = Data([0x52,0x49,0x46,0x46,0x64,0x06,0x00,0x00,0x57,0x41,0x56,0x45,
                         0x66,0x6d,0x74,0x20,0x10,0x00,0x00,0x00,0x01,0x00,0x01,0x00,
                         0x40,0x1f,0x00,0x00,0x80,0x3e,0x00,0x00,0x02,0x00,0x10,0x00,
                         0x64,0x61,0x74,0x61,0x40,0x06,0x00,0x00])
        data.append(Data(repeating: 0, count: 1600))
        return data
    }
}
