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

    @State private var document: MarkdownDocument?
    @State private var didFail = false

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
        if let document {
            ScrollView(.vertical) {
                MarkdownBlocksView(document: document)
                    .padding(EdgeInsets(top: 48, leading: 52, bottom: 48, trailing: 52))
                    .textSelection(.enabled)
            }
            .scrollIndicators(.automatic)
        } else if didFail {
            VStack(spacing: Spacing.sm) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(Typography.title2)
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
        didFail = false
        document = nil
        let loaded = await MarkdownDocumentStore.shared.document(for: url)
        guard !Task.isCancelled else { return }
        document = loaded
        didFail = loaded == nil
    }
}