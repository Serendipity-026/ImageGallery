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

    private var documents: [URL: MarkdownDocument] = [:]
    private var failures: Set<URL> = []

    private init() {}

    func document(for url: URL) async -> MarkdownDocument? {
        if let document = documents[url] { return document }
        if failures.contains(url) { return nil }

        let parsed = await Task.detached(priority: .userInitiated) {
            MarkdownDocumentStore.loadDocument(at: url)
        }.value

        guard let parsed else {
            failures.insert(url)
            return nil
        }
        documents[url] = parsed
        return parsed
    }

    private nonisolated static func loadDocument(at url: URL) -> MarkdownDocument? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
        guard let text else { return nil }
        return MarkdownDocumentParser.parse(text)
    }
}
