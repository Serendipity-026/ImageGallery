//
//  MarkdownPaperView.swift
//  ImageGallery
//
//  The Markdown reading page in the document viewer. Content is parsed off the
//  main actor and replayed as blocks on the shared paper card, so a Markdown
//  file reads like a document page instead of Quick Look's canvas sheet.
//

import SwiftUI

struct MarkdownPaperView: View {
    let url: URL
    var photoID: UUID? = nil
    /// A document already parsed by the thumbnail pass. Starting from it keeps
    /// the first viewer frame on the page instead of a spinner.
    var initialDocument: MarkdownDocument? = nil

    @State private var document: MarkdownDocument?
    @State private var didFail = false

    private var displayedDocument: MarkdownDocument? {
        document ?? initialDocument
    }

    var body: some View {
        DocumentPaperPage(aspect: DocumentPageMetrics.portraitAspect, photoID: photoID) {
            paper
        }
        .task(id: url) {
            await load()
        }
    }

    @ViewBuilder
    private var paper: some View {
        if let displayedDocument {
            ScrollView(.vertical) {
                MarkdownBlocksView(document: displayedDocument, usesLazyStack: true)
                    .padding(MarkdownPaperLayout.insets)
                    .textSelection(.enabled)
            }
            .scrollIndicators(.automatic)
        } else if didFail {
            VStack(spacing: Spacing.sm) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(Typography.largeTitle)
                    .foregroundStyle(Surface.textTertiary)
                Text(Copy.detailLoadFailed)
                    .font(Typography.body)
                    .foregroundStyle(Surface.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(Spacing.xxl)
        } else {
            ProgressView()
                .controlSize(.small)
        }
    }

    private func load() async {
        document = nil
        didFail = false

        // The grid thumbnail already parsed this file. Adopt that document
        // before the first paint so the transition lands on the laid-out page,
        // not a progress indicator.
        if let cached = MarkdownDocumentStore.shared.cachedDocument(for: url) {
            document = cached
            return
        }

        let loaded = await MarkdownDocumentStore.shared.document(for: url)
        guard !Task.isCancelled else { return }
        document = loaded
        didFail = loaded == nil
    }
}
