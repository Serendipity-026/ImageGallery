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
        #expect(request.batchID == nil)
    }

    @Test func acceptsValidBatchIDAndGroupsRequests() throws {
        let batchID = "3F2504E0-4F89-11D3-9A0C-0305E82C3301"
        let firstURL = try #require(URL(string: "https://images.example.com/a.jpg"))
        let secondURL = try #require(URL(string: "https://images.example.com/b.jpg"))
        let first = try #require(WebImageImportRequest(imageURL: firstURL, batchID: batchID))
        let second = try #require(WebImageImportRequest(imageURL: secondURL, batchID: batchID))

        let batch = WebImageImportBatch(requests: [first, second])

        #expect(batch.requests.count == 2)
        #expect(batch.requests.allSatisfy { $0.batchID == batchID })
        #expect(WebImageImportRequest(imageURL: firstURL, batchID: "bad-id") == nil)
    }

    @Test func rejectsNonSecureOrHostlessURLs() throws {
        let insecure = try #require(URL(string: "http://images.example.com/photo.jpg"))
        let hostless = try #require(URL(string: "https:/photo.jpg"))

        #expect(WebImageImportRequest(imageURL: insecure) == nil)
        #expect(WebImageImportRequest(imageURL: hostless) == nil)
    }
}
