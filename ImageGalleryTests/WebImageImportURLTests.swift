import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct WebImageImportURLTests {
    @Test func acceptsOnlyTheScopedWebImportRoute() throws {
        let imageURL = "https://images.example.com/photo.jpg"
        let pageURL = "https://www.example.com/article"
        var components = URLComponents()
        components.scheme = "imagegallery"
        components.host = "web-import"
        components.queryItems = [
            URLQueryItem(name: "imageURL", value: imageURL),
            URLQueryItem(name: "pageURL", value: pageURL)
        ]
        let requestURL = try #require(components.url)

        let request = try #require(AppDelegate.webImageImportRequest(from: requestURL))

        #expect(request.imageURL.absoluteString == imageURL)
        #expect(request.sourcePageURL?.absoluteString == pageURL)
        #expect(request.batchID == nil)
    }

    @Test func acceptsBatchIDForOnePickerSession() throws {
        let batchID = "3F2504E0-4F89-11D3-9A0C-0305E82C3301"
        let requestURL = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://images.example.com/p.jpg&batchId=\(batchID)"
        ))

        let request = try #require(AppDelegate.webImageImportRequest(from: requestURL))

        #expect(request.batchID == batchID)
    }

    @Test func rejectsMalformedBatchID() throws {
        let malformed = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://images.example.com/p.jpg&batchId=not-a-uuid"
        ))

        #expect(AppDelegate.webImageImportRequest(from: malformed) == nil)
    }

    @Test func rejectsUnrelatedOrInsecureWebImportURLs() throws {
        let unrelated = try #require(URL(string: "imagegallery://open?photoId=not-a-uuid"))
        let insecure = try #require(URL(string: "imagegallery://web-import?imageURL=http://images.example.com/photo.jpg"))

        #expect(AppDelegate.webImageImportRequest(from: unrelated) == nil)
        #expect(AppDelegate.webImageImportRequest(from: insecure) == nil)
    }

    @Test func rejectsUnknownDuplicateOrOversizedQueryItems() throws {
        let unknown = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://images.example.com/p.jpg&cmd=delete"
        ))
        #expect(AppDelegate.webImageImportRequest(from: unknown) == nil)

        let duplicate = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://images.example.com/p.jpg&imageURL=https://other.example.org/p.jpg"
        ))
        #expect(AppDelegate.webImageImportRequest(from: duplicate) == nil)

        let oversized = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://images.example.com/"
                + String(repeating: "a", count: 2_100)
        ))
        #expect(AppDelegate.webImageImportRequest(from: oversized) == nil)
    }

    @Test func rejectsPrivateNetworkImageURLs() throws {
        let loopback = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://127.0.0.1/p.jpg"
        ))
        #expect(AppDelegate.webImageImportRequest(from: loopback) == nil)

        let privateHost = try #require(URL(
            string: "imagegallery://web-import?imageURL=https://printer.local/p.jpg"
        ))
        #expect(AppDelegate.webImageImportRequest(from: privateHost) == nil)
    }
}
