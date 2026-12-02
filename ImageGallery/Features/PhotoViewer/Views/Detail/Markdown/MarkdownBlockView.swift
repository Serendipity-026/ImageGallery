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
        var result = Text("")
        for run in attributed.runs {
            var piece = AttributedString(attributed[run.range])
            if run.inlinePresentationIntent?.contains(.code) == true {
                piece.font = Typography.documentCode
            }
            result = result + Text(piece)
        }
        return result.font(font)
    }
}

struct MarkdownBlocksView: View {
    let document: MarkdownDocument
    /// The viewer scrolls a long document, so it only needs the blocks that are
    /// on screen. The thumbnail renderer still uses an eager stack: ImageRenderer
    /// measures the whole page and a lazy stack would only draw the viewport.
    var usesLazyStack: Bool = false

    var body: some View {
        Group {
            if usesLazyStack {
                LazyVStack(alignment: .leading, spacing: 14) {
                    blocks
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    blocks
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var blocks: some View {
        ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
            MarkdownBlockView(block: block)
        }
    }
}

struct MarkdownBlockView: View {
    let block: MarkdownBlock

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
            MarkdownTableView(table: table)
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
        MarkdownInlineText.text(text, font: Typography.body)
            .font(Typography.body)
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func codeBlock(code: String, language: String?) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let language, !language.isEmpty {
                Text(language.uppercased())
                    .font(Typography.caption2)
                    .foregroundStyle(Surface.textSecondary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(Typography.documentCode)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(Spacing.md)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DocumentPaperPalette.codeBackground)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
    }

    private func quote(_ text: AttributedString) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Rectangle()
                .fill(DocumentPaperPalette.rule)
                .frame(width: 3)
            MarkdownInlineText.text(text, font: Typography.body)
                .font(Typography.body)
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
            MarkdownInlineText.text(item.text, font: Typography.body)
                .font(Typography.body)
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
                .font(Typography.body)
                .foregroundStyle(Surface.textSecondary)
        } else if list.isOrdered {
            Text(orderedMarker(item))
                .font(Typography.documentCode)
                .foregroundStyle(Surface.textSecondary)
        } else {
            Text("\u{2022}")
                .font(Typography.body)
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
                        MarkdownInlineText.text(cell, font: Typography.body)
                            .font(Typography.body)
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