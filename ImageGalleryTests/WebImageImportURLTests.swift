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
    }

    @Test func rejectsUnrelatedOrInsecureWebImportURLs() throws {
        let unrelated = try #require(URL(string: "imagegallery://open?photoId=not-a-uuid"))
        let insecure = try #require(URL(string: "imagegallery://web-import?imageURL=http://images.example.com/photo.jpg"))

        #expect(AppDelegate.webImageImportRequest(from: unrelated) == nil)
        #expect(AppDelegate.webImageImportRequest(from: insecure) == nil)
    }
}
