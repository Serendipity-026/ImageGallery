import Foundation
import Testing
@testable import ImageGallery

struct WebImageImportRequestTests {
    @Test func acceptsSecureImageAndOptionalPageURLs() throws {
        let imageURL = try #require(URL(string: "https://images.example.com/photo.jpg"))
        let pageURL = try #require(URL(string: "https://www.example.com/post"))

        let request = try #require(WebImageImportRequest(imageURL: imageURL, sourcePageURL: pageURL))

        #expect(request.imageURL == imageURL)
        #expect(request.sourcePageURL == pageURL)
        #expect(request.suggestedFilename == "photo.jpg")
    }

    @Test func rejectsNonSecureOrHostlessURLs() throws {
        let insecure = try #require(URL(string: "http://images.example.com/photo.jpg"))
        let hostless = try #require(URL(string: "https:/photo.jpg"))

        #expect(WebImageImportRequest(imageURL: insecure) == nil)
        #expect(WebImageImportRequest(imageURL: hostless) == nil)
    }
}
