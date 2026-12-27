//
//  MarkdownDocumentStore.swift
//  ImageGallery
//
//  Reads and parses Markdown documents for the viewer. Parsing happens off the
//  main actor once per file, then the immutable block model is cached; the
//  paper renderer only replays blocks on later openings.
//

import Foundation

@MainActor
final class MarkdownDocumentStore {
    static let shared = MarkdownDocumentStore()

    nonisolated struct Revision: Equatable, Sendable {
        let modified: Date
        let size: UInt64
        let fileNumber: UInt64

        init?(_ url: URL) {
            guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
                  let modified = attributes[.modificationDate] as? Date,
                  let size = attributes[.size] as? NSNumber else { return nil }
            self.modified = modified
            self.size = size.uint64Value
            fileNumber = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
        }
    }

    nonisolated struct Entry: Sendable {
        let revision: Revision
        let document: MarkdownDocument
    }

    private var documents: [URL: Entry] = [:]
    private var inFlight: [URL: Task<Entry?, Never>] = [:]
    private var recent: [URL] = []
    private let capacity = 12

    private init() {}

    func document(for url: URL) async -> MarkdownDocument? {
        await entry(for: url)?.document
    }

    /// Validate once per open, never on a SwiftUI body update. A thumbnail and
    /// its reader can share both the metadata check and the parse.
    func entry(for url: URL) async -> Entry? {
        if let task = inFlight[url] { return await task.value }
        let cached = documents[url]
        let task = Task.detached(priority: .userInitiated) { () -> Entry? in
            for _ in 0..<2 {
                guard let revision = Revision(url) else { return nil }
                if let cached, cached.revision == revision { return cached }
                guard let document = MarkdownDocumentStore.loadDocument(at: url) else { return nil }
                if Revision(url) == revision { return Entry(revision: revision, document: document) }
            }
            return nil
        }
        inFlight[url] = task
        let result = await task.value
        inFlight[url] = nil
        recent.removeAll { $0 == url }
        documents[url] = result
        if result != nil {
            recent.append(url)
            if recent.count > capacity { documents[recent.removeFirst()] = nil }
        }
        return result
    }

    private nonisolated static func loadDocument(at url: URL) -> MarkdownDocument? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
        guard let text else { return nil }
        return MarkdownDocumentParser.parse(text)
    }
}
