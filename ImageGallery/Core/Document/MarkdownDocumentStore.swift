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

    typealias Revision = LocalFileRevision

    nonisolated struct Entry: Sendable {
        let revision: Revision
        let document: MarkdownDocument
        let units: Int

        init(revision: Revision, document: MarkdownDocument) {
            self.revision = revision
            self.document = document
            // Count on the parsing worker. A single list or table can hold
            // thousands of independently attributed strings.
            units = document.blocks.reduce(0) { count, block in
                switch block {
                case .list(let list): count + list.items.count
                case .table(let table): count + table.header.count * (1 + table.rows.count)
                default: count + 1
                }
            }
        }
    }

    // Source bytes and attributed text counts are independent bounds, not a
    // prediction of RSS. Oversized documents remain readable by the caller.
    struct Cache {
        var byteLimit: UInt64 = 8 * 1024 * 1024
        var unitLimit = 32_768
        private var recent: [(url: URL, entry: Entry)] = []

        subscript(url: URL) -> Entry? {
            get { recent.first { $0.url == url }?.entry }
            set {
                recent.removeAll { $0.url == url }
                guard let newValue, newValue.revision.size <= byteLimit, newValue.units <= unitLimit else { return }
                recent.append((url, newValue))
                while recent.count > 12 || recent.reduce(0, { $0 + $1.entry.units }) > unitLimit
                    || recent.reduce(UInt64(0), { $0 + $1.entry.revision.size }) > byteLimit {
                    recent.removeFirst()
                }
            }
        }
    }

    private var documents = Cache()
    private var inFlight: [URL: Task<Entry?, Never>] = [:]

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
        documents[url] = result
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
