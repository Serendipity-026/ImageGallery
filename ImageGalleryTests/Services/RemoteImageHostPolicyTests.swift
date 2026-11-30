import Foundation
import Testing
@testable import ImageGallery

struct RemoteImageHostPolicyTests {
    @Test func acceptsPublicHTTPSImageURLs() throws {
        for value in [
            "https://images.example.com/photo.jpg",
            "https://cdn.example.org:443/a/b.png"
        ] {
            let url = try #require(URL(string: value))
            #expect(RemoteImageHostPolicy.isAllowed(url), "\(value)")
        }
    }

    @Test func rejectsLoopbackPrivateAndMetadataHosts() throws {
        for value in [
            "https://127.0.0.1/a.jpg",
            "https://10.0.0.5/a.jpg",
            "https://192.168.1.1/a.jpg",
            "https://169.254.169.254/latest/meta-data",
            "https://2130706433/a.jpg",
            "https://0x7f000001/a.jpg",
            "https://localhost/a.jpg",
            "https://printer.local/a.jpg",
            "https://metadata.google.internal/a.jpg",
            "https://instance-data/latest/meta-data",
            "https://instance-data.ec2.internal/latest/meta-data",
            "https://foo_bar.example.com/a.jpg",
            "https://[::1]/a.jpg"
        ] {
            let url = try #require(URL(string: value))
            #expect(!RemoteImageHostPolicy.isAllowed(url), "\(value)")
        }
    }

    @Test func rejectsInsecureOrAmbiguousURLs() throws {
        for value in [
            "http://images.example.com/photo.jpg",
            "https://evil.com@169.254.169.254/a.jpg",
            "https://images.example.com:8080/a.jpg",
            "file:///etc/passwd",
            "https:/photo.jpg",
            "https://images.example.com/" + String(repeating: "a", count: 3_000)
        ] {
            let url = try #require(URL(string: value))
            #expect(!RemoteImageHostPolicy.isAllowed(url), "\(value)")
        }
    }
}
