import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct WebImageImportURLTests {
    @Test func webPageRouteValidatesMetadataAndDoesNotImportBeforeConfirmation() throws {
        var components = URLComponents()
        components.scheme = "imagegallery"; components.host = "web-page-import"
        components.queryItems = [URLQueryItem(name: "pageURL", value: "https://example.com/article"), URLQueryItem(name: "title", value: "网页标题"), URLQueryItem(name: "coverURL", value: "https://example.com/cover.jpg")]
        let route = try #require(components.url)
        let request = try #require(AppDelegate.webPageImportRequest(from: route))
        #expect(request.title == "网页标题")
        #expect(request.coverURL?.absoluteString == "https://example.com/cover.jpg")
        components.queryItems?.append(URLQueryItem(name: "title", value: "duplicate"))
        #expect(AppDelegate.webPageImportRequest(from: try #require(components.url)) == nil)
        components.queryItems = [URLQueryItem(name: "pageURL", value: "https://example.com"), URLQueryItem(name: "title", value: "test"), URLQueryItem(name: "coverURL", value: "http://localhost/image")]
        #expect(AppDelegate.webPageImportRequest(from: try #require(components.url)) == nil)
    }
    @Test func incomingLinkWaitsForConfirmationAndPreservesSource() throws {
        let queue = WebImportConfirmationQueue()
        let observer = NotificationCenter.default.addObserver(forName: .pendingWebImageImport, object: nil, queue: nil) { notification in
            guard let batch = notification.object as? WebImageImportBatch else { return }
            MainActor.assumeIsolated { queue.enqueue(batch) }
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        var components = URLComponents()
        components.scheme = "imagegallery"
        components.host = "web-import"
        components.queryItems = [
            URLQueryItem(name: "imageURL", value: "https://example.com/image.png"),
            URLQueryItem(name: "pageURL", value: "https://example.com/inspiration")
        ]
        AppDelegate.handleOpenURL(try #require(components.url))

        guard case .images(let batch) = queue.current else { Issue.record("Missing image confirmation"); return }
        #expect(batch.requests.count == 1)
        #expect(batch.requests[0].sourcePageURL?.absoluteString == "https://example.com/inspiration")
        #expect(!queue.importing)
        queue.cancel()
        queue.confirmationDismissed()
        #expect(queue.current == nil)
    }
    @Test func builtApplicationDeclaresWebImportScheme() throws {
        let types = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        #expect(types.contains { ($0["CFBundleURLSchemes"] as? [String])?.contains("imagegallery") == true })
    }
    @Test func rejectsMalformedSourcePageInsteadOfDroppingIt() throws {
        var components = URLComponents()
        components.scheme = "imagegallery"
        components.host = "web-import"
        components.queryItems = [
            URLQueryItem(name: "imageURL", value: "https://example.com/photo.jpg"),
            URLQueryItem(name: "pageURL", value: "https://[")
        ]
        #expect(AppDelegate.webImageImportRequest(from: try #require(components.url)) == nil)
    }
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
