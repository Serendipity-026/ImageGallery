import Foundation
import Testing
@testable import ImageGallery

struct WebImageImportRequestTests {
    @MainActor @Test(arguments: [true, false])
    func mixedConfirmationsRejectLateAndDuplicateEvents(pageFirst: Bool) throws {
        let url = try #require(URL(string: "https://example.com/photo.jpg"))
        let page = try #require(WebPageImportRequest(pageURL: url, title: "Page", coverURL: nil))
        let image = try #require(WebImageImportRequest(imageURL: url))
        let batch = WebImageImportBatch(requests: [image, image])
        let queue = WebImportConfirmationQueue()
        if pageFirst { queue.enqueue(page) } else { queue.enqueue(batch) }
        let first = try #require(queue.confirm())
        #expect(queue.confirm() == nil)
        queue.confirmationDismissed()
        if pageFirst { queue.enqueue(batch) } else { queue.enqueue(page) }
        queue.enqueue(WebImageImportBatch(requests: [image]))
        queue.importFinished(id: UUID())
        #expect(queue.current == nil)
        queue.importFinished(id: first)
        #expect(queue.current == (pageFirst ? .images(batch) : .page(page)))
        let second = try #require(queue.confirm())
        queue.confirmationDismissed()
        queue.importFinished(id: first)
        #expect(queue.importing && queue.current == nil)
        queue.importFinished(id: second)
        #expect(queue.current == .images(WebImageImportBatch(requests: [image])))
        queue.cancel()
        queue.enqueue(page)
        #expect(queue.current == nil)
        queue.confirmationDismissed()
        #expect(queue.current == .page(page))
    }

    @Test func batchDistinguishesMultipleSourceHosts() throws {
        let first = try #require(WebImageImportRequest(imageURL: URL(string: "https://images.example.com/one.png")!, sourcePageURL: URL(string: "https://example.com/page")!))
        let samePage = try #require(WebImageImportRequest(imageURL: URL(string: "https://cdn.example.net/two.png")!, sourcePageURL: URL(string: "https://example.com/other")!))
        let different = try #require(WebImageImportRequest(imageURL: URL(string: "https://other.example.org/three.png")!))
        #expect(!WebImageImportBatch(requests: [first, samePage]).hasMultipleSourceHosts)
        #expect(WebImageImportBatch(requests: [first, different]).hasMultipleSourceHosts)
    }
    @MainActor @Test func pickerRequestsAreCoalescedBeforeConfirmation() async throws {
        var batches: [WebImageImportBatch] = []
        let coordinator = PendingWebImportCoordinator { batches.append($0) }
        let batchID = UUID().uuidString
        let first = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/first.png")!, batchID: batchID))
        let second = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/second.png")!, batchID: batchID))
        coordinator.enqueue(first)
        coordinator.enqueue(second)
        #expect(batches.isEmpty)
        for _ in 0..<100 {
            if !batches.isEmpty { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(batches.count == 1)
        #expect(batches.first?.requests == [first, second])
    }
    @MainActor @Test func confirmationsWaitForPriorImportAndDismissal() throws {
        let first = WebImageImportBatch(requests: [try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/1.png")!))])
        let second = WebImageImportBatch(requests: [try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/2.png")!))])
        let queue = WebImportConfirmationQueue()
        queue.enqueue(first)
        queue.enqueue(second)
        #expect(queue.current == .images(first))
        #expect(queue.waiting.count == 1)
        let id = try #require(queue.confirm())
        queue.confirmationDismissed()
        #expect(queue.current == nil)
        queue.importFinished(id: id)
        queue.presentNextIfPossible()
        #expect(queue.current == .images(second))
        #expect(queue.waiting.isEmpty)
        queue.cancel()
        queue.enqueue(first)
        #expect(queue.current == nil)
        queue.confirmationDismissed()
        #expect(queue.current == .images(first))
    }

    @MainActor @Test func fastImportWaitsForConfirmationDismissal() throws {
        let request = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/image.png")!))
        let batch = WebImageImportBatch(requests: [request])
        let queue = WebImportConfirmationQueue()
        queue.enqueue(batch)
        queue.enqueue(batch)
        let id = try #require(queue.confirm())
        queue.importFinished(id: id)
        #expect(queue.current == nil)
        queue.confirmationDismissed()
        #expect(queue.current == .images(batch))
    }
    @Test func downloadFailureReasonsAreSpecificAndDoNotExposeURLs() throws {
        let failingURL = try #require(URL(string: "https://example.com/private?token=secret"))
        let size = WebImageDownloadService.failureReason(for: WebImageDownloadService.DownloadError.fileTooLarge)
        let format = WebImageDownloadService.failureReason(for: WebImageDownloadService.DownloadError.unexpectedContentType)
        #expect(size != format)
        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorCannotConnectToHost,
                            userInfo: [NSURLErrorFailingURLErrorKey: failingURL])
        let reason = WebImageDownloadService.failureReason(for: error)
        #expect(!reason.contains("secret"))
        #expect(!reason.contains("example.com"))
    }
    @Test func importedNameUsesValidatedFileExtension() throws {
        let request = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/flower.exe")!))
        #expect(request.importedFilename(downloadedURL: URL(fileURLWithPath: "/tmp/random.png")) == "flower.png")
        let extensionless = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/photo")!))
        #expect(extensionless.importedFilename(downloadedURL: URL(fileURLWithPath: "/tmp/random.jpg")) == "photo.jpg")
    }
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
