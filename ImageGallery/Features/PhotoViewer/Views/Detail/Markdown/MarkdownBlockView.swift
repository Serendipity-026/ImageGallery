//
//  MarkdownBlockView.swift
//  ImageGallery
//
//  SwiftUI rendering of the parsed Markdown blocks on the document paper.
//  Typography comes from semantic tokens only (see Typography.document*), so
//  the page follows Dynamic Type and the production typography contract.
//

import SwiftUI

/// Inline text builder: Markdown emphasis and links come from the attributed
/// string itself; inline code is the one run attribute the paper needs to map
/// onto a token (monospaced body).
enum MarkdownInlineText {
    static func text(_ attributed: AttributedString, font: Font) -> Text {
        var result = AttributedString()
        for run in attributed.runs {
            var piece = AttributedString(attributed[run.range])
            if run.inlinePresentationIntent?.contains(.code) == true {
                piece.font = Typography.documentCode
            }
            if let link = run.link {
                if MarkdownLink.canOpen(link) || link.relativeString.hasPrefix("#") {
                    piece.underlineStyle = .single
                } else {
                    piece.link = nil
                }
            }
            result.append(piece)
        }
        return Text(result).font(font)
    }
}

struct MarkdownBlocksView: View {
    let document: MarkdownDocument
    var viewport: MarkdownViewport?
    var firstBlock = 0

    var body: some View {
        Group {
            if viewport != nil {
                LazyVStack(alignment: .leading, spacing: MarkdownPaperLayout.blockSpacing) {
                    blocks
                }
                .scrollTargetLayout()
            } else {
                VStack(alignment: .leading, spacing: MarkdownPaperLayout.blockSpacing) {
                    blocks
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var blocks: some View {
        let end = viewport == nil ? min(document.blocks.count, firstBlock + MarkdownPaperLayout.pageBlockLimit)
            : document.blocks.count
        ForEach(firstBlock..<end, id: \.self) { index in
            if let viewport {
                MarkdownBlockView(block: document.blocks[index], reading: true)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("markdown-viewport")) } action: {
                        viewport.frames[index] = $0
                    }
                    .onDisappear { viewport.frames[index] = nil }
            } else {
                MarkdownBlockView(block: document.blocks[index])
            }
        }
    }
}

struct MarkdownBlockView: View {
    let block: MarkdownBlock
    var reading = false

    var body: some View {
        switch block {
        case let .heading(level, text):
            heading(level: level, text: text)
        case let .paragraph(text):
            paragraph(text)
        case let .codeBlock(code, language):
            codeBlock(code: code, language: language)
        case let .quote(text):
            quote(text)
        case .horizontalRule:
            Rectangle()
                .fill(DocumentPaperPalette.rule)
                .frame(height: 1)
                .padding(.vertical, Spacing.xs)
        case let .table(table):
            overflow { MarkdownTableView(table: table) }
        case let .list(list):
            MarkdownListView(list: list)
        }
    }

    private func heading(level: Int, text: AttributedString) -> some View {
        MarkdownInlineText.text(text, font: headingFont(level))
            .font(headingFont(level))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, level <= 2 ? Spacing.sm : Spacing.xs)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: Typography.documentTitle
        case 2: Typography.documentHeading
        case 3: Typography.documentSubheading
        default: Typography.documentMinorHeading
        }
    }

    private func paragraph(_ text: AttributedString) -> some View {
        MarkdownInlineText.text(text, font: Typography.documentBody)
            .font(Typography.documentBody)
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func codeBlock(code: String, language: String?) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack {
                if let language, !language.isEmpty {
                    Text(verbatim: language.uppercased()).lineLimit(1)
                }
                Spacer(minLength: Spacing.sm)
                if reading { CopyCodeButton(code: code) }
            }
            .font(Typography.caption)
            .foregroundStyle(Surface.textSecondary)
            .frame(height: Spacing.lg)
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.sm)
            .textSelection(.disabled)
            overflow {
                Text(verbatim: code)
                    .font(Typography.documentCode)
                    .fixedSize(horizontal: true, vertical: true)
                    .padding(Spacing.md)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DocumentPaperPalette.codeBackground)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
    }

    // Keep native scrolling local to overflowing blocks. Static renderers
    // cannot draw an NSScrollView, so thumbnails clip the same leading slice.
    @ViewBuilder
    private func overflow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if reading {
            ViewThatFits(in: .horizontal) {
                content().fixedSize(horizontal: true, vertical: true)
                ScrollView(.horizontal) { content() }
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            content()
                .fixedSize(horizontal: true, vertical: true)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .clipped()
        }
    }

    private func quote(_ text: AttributedString) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Rectangle()
                .fill(DocumentPaperPalette.rule)
                .frame(width: 3)
            MarkdownInlineText.text(text, font: Typography.documentBody)
                .font(Typography.documentBody)
                .foregroundStyle(Surface.textSecondary)
                .lineSpacing(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct MarkdownListView: View {
    let list: MarkdownList

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { _, item in
                row(item)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ item: MarkdownListItem) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            marker(item)
                .frame(width: 22, alignment: .trailing)
            MarkdownInlineText.text(item.text, font: Typography.documentBody)
                .font(Typography.documentBody)
                .lineSpacing(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, CGFloat(item.level) * Spacing.lg)
    }

    @ViewBuilder
    private func marker(_ item: MarkdownListItem) -> some View {
        if let checked = item.checkbox {
            Image(systemName: checked ? "checkmark.square.fill" : "square")
                .font(Typography.documentBody)
                .foregroundStyle(Surface.textSecondary)
        } else if list.isOrdered {
            Text(orderedMarker(item))
                .font(Typography.documentCode)
                .foregroundStyle(Surface.textSecondary)
        } else {
            Text("\u{2022}")
                .font(Typography.documentBody)
                .foregroundStyle(Surface.textSecondary)
        }
    }

    private func orderedMarker(_ item: MarkdownListItem) -> String {
        let number = item.ordinal ?? list.startIndex
        return String(number) + "."
    }
}

private struct MarkdownTableView: View {
    let table: MarkdownTable

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: Spacing.lg, verticalSpacing: Spacing.sm) {
            GridRow {
                ForEach(Array(table.header.enumerated()), id: \.offset) { index, cell in
                    MarkdownInlineText.text(cell, font: Typography.headline)
                        .font(Typography.headline)
                        .frame(maxWidth: MarkdownPaperLayout.textWidth * 0.6, alignment: Alignment(horizontal: columnAlignment(index), vertical: .top))
                        .gridColumnAlignment(columnAlignment(index))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Divider()
                .gridCellUnsizedAxes(.horizontal)
                .gridCellColumns(table.columns.count)
            ForEach(Array(table.rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { index, cell in
                        MarkdownInlineText.text(cell, font: Typography.documentBody)
                            .font(Typography.documentBody)
                            .frame(maxWidth: MarkdownPaperLayout.textWidth * 0.6, alignment: Alignment(horizontal: columnAlignment(index), vertical: .top))
                            .gridColumnAlignment(columnAlignment(index))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func columnAlignment(_ index: Int) -> HorizontalAlignment {
        guard table.columns.indices.contains(index) else { return .leading }
        switch table.columns[index].alignment {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}
private struct CopyCodeButton: View {
    let code: String
    @State private var receipt: UUID?

    var body: some View {
        Button(receipt == nil ? Copy.copyCode : Copy.codeCopied) {
            let board = NSPasteboard.general
            board.clearContents()
            if board.setString(code, forType: .string) { receipt = UUID() }
        }
        .buttonStyle(.plain)
        .fixedSize()
        .task(id: receipt) {
            guard receipt != nil else { return }
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled { receipt = nil }
        }
    }
}
