//
//  AppDelegate+URLScheme.swift
//  ImageGallery
//
//  Handles imagegallery://open?photoId=UUID and the Safari web-collection link.

import AppKit
import os
import Observation

extension Notification.Name {
    /// A batch of web-import requests waiting for one explicit confirmation.
    /// The notification object is a `WebImageImportBatch`.
    static let pendingWebImageImport = Notification.Name(
        "com.iridescent.ImageGallery.pendingWebImageImport"
    )
    static let webImageImportFinished = Notification.Name("com.iridescent.ImageGallery.webImageImportFinished")
    static let pendingWebPageImport = Notification.Name("com.iridescent.ImageGallery.pendingWebPageImport")
}

/// Serializes confirmation and the subsequent import as one operation.
@MainActor @Observable
final class WebImportConfirmationQueue {
    enum Item: Equatable {
        case images(WebImageImportBatch)
        case page(WebPageImportRequest)
    }

    private(set) var current: Item?
    private(set) var waiting: [Item] = []
    private var activeID: UUID?
    private var awaitingDismissal = false

    var importing: Bool { activeID != nil }
    var waitingImageCount: Int {
        waiting.filter { if case .images = $0 { true } else { false } }.count
    }

    func enqueue(_ batch: WebImageImportBatch) {
        guard !batch.requests.isEmpty else { return }
        waiting.append(.images(batch))
        presentNextIfPossible()
    }

    func enqueue(_ page: WebPageImportRequest) {
        waiting.append(.page(page))
        presentNextIfPossible()
    }

    /// A confirmation can span multiple download and duplicate-check tasks.
    func confirm() -> UUID? {
        guard current != nil else { return nil }
        let id = UUID()
        current = nil
        activeID = id
        awaitingDismissal = true
        return id
    }

    func cancel() {
        guard current != nil else { return }
        current = nil
        awaitingDismissal = true
    }

    func importFinished(id: UUID) {
        guard activeID == id else { return }
        activeID = nil
        presentNextIfPossible()
    }

    func confirmationDismissed() {
        awaitingDismissal = false
        presentNextIfPossible()
    }

    func presentNextIfPossible() {
        guard current == nil, !importing, !awaitingDismissal, !waiting.isEmpty else { return }
        current = waiting.removeFirst()
    }
}

/// Coalesces the individual URLs delivered by one picker session into a single
/// confirmation. Requests without a batch ID keep the original immediate
/// right-click behavior; nothing here starts a download or writes to the library.
@MainActor
final class PendingWebImportCoordinator {
    static let shared = PendingWebImportCoordinator()

    private static let maximumBatchSize = 20
    private static let coalescingNanoseconds: UInt64 = 300_000_000

    private var groups: [String: [WebImageImportRequest]] = [:]
    private var flushTasks: [String: Task<Void, Never>] = [:]
    private let publishBatch: @MainActor (WebImageImportBatch) -> Void

    init(publishBatch: @escaping @MainActor (WebImageImportBatch) -> Void = {
        NotificationCenter.default.post(name: .pendingWebImageImport, object: $0)
    }) {
        self.publishBatch = publishBatch
    }

    func enqueue(_ request: WebImageImportRequest) {
        guard let batchID = request.batchID else {
            publish(WebImageImportBatch(requests: [request]))
            return
        }

        var group = groups[batchID] ?? []
        guard group.count < Self.maximumBatchSize else { return }
        group.append(request)
        groups[batchID] = group
        flushTasks[batchID]?.cancel()
        flushTasks[batchID] = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: Self.coalescingNanoseconds)
            guard !Task.isCancelled else { return }
            self?.flush(batchID: batchID)
        }
    }

    private func flush(batchID: String) {
        flushTasks[batchID] = nil
        guard let requests = groups.removeValue(forKey: batchID), !requests.isEmpty else { return }
        publish(WebImageImportBatch(requests: requests))
    }

    private func publish(_ batch: WebImageImportBatch) {
        publishBatch(batch)
    }
}

extension AppDelegate {
    static func handleOpenURL(_ url: URL) {
        guard url.scheme == "imagegallery" else { return }
        if url.host == "open",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let photoId = components.queryItems?.first(where: { $0.name == "photoId" })?.value,
           let id = UUID(uuidString: photoId) {
            PendingPhotoOpenRequestStore.save(.photoID(id))
            ExternalCommandBridge.post(.selectPhoto(id))
            Logger.app.info("imagegallery://open?photoId=\(photoId, privacy: .public) — pending")
        } else if let request = webPageImportRequest(from: url) {
            NotificationCenter.default.post(name: .pendingWebPageImport, object: request)
        } else if let request = webImageImportRequest(from: url) {
            // Any local process can open this URL scheme. Never start a
            // download or write to the library without explicit confirmation.
            PendingWebImportCoordinator.shared.enqueue(request)
        }
    }

    static func webPageImportRequest(from url: URL) -> WebPageImportRequest? {
        guard url.scheme == "imagegallery", url.host == "web-page-import",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.path.isEmpty, components.fragment == nil,
              let items = components.queryItems else { return nil }
        var values: [String: String] = [:]
        for item in items {
            guard ["pageURL", "title", "coverURL"].contains(item.name), values[item.name] == nil,
                  let value = item.value, value.utf8.count <= 2_048 else { return nil }
            values[item.name] = value
        }
        guard let raw = values["pageURL"], let page = URL(string: raw), let title = values["title"] else { return nil }
        let cover = values["coverURL"].flatMap(URL.init(string:))
        guard values["coverURL"] == nil || cover != nil else { return nil }
        return WebPageImportRequest(pageURL: page, title: title, coverURL: cover)
    }

    static func webImageImportRequest(from url: URL) -> WebImageImportRequest? {
        guard url.scheme == "imagegallery",
              url.host == "web-import",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems,
              !queryItems.isEmpty else { return nil }

        // Reject unknown keys, duplicate keys and oversized values.
        let allowedKeys: Set<String> = ["imageURL", "pageURL", "batchId"]
        var values: [String: String] = [:]
        for item in queryItems {
            guard allowedKeys.contains(item.name),
                  values[item.name] == nil,
                  let value = item.value,
                  value.utf8.count <= RemoteImageHostPolicy.maximumURLLength else { return nil }
            values[item.name] = value
        }

        guard let imageURLString = values["imageURL"],
              let imageURL = URL(string: imageURLString) else { return nil }
        let pageURL = values["pageURL"].flatMap(URL.init(string:))
        guard values["pageURL"] == nil || pageURL != nil else { return nil }
        return WebImageImportRequest(
            imageURL: imageURL,
            sourcePageURL: pageURL,
            batchID: values["batchId"]
        )
    }
}
