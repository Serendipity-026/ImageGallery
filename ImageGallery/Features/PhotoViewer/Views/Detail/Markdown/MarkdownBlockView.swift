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
    var columnWidth = MarkdownPaperLayout.textWidth
    var snapshotHeight = MarkdownPaperLayout.pageHeight
    var snapshot: MarkdownViewport?

    // Bound the distance over which a lazy stack estimates row heights.
    // A single 12,000-row stack can stop before the actual last paragraph.
    private static let batchSize = 512

    var body: some View {
        VStack(alignment: .leading, spacing: MarkdownPaperLayout.blockSpacing) {
            if viewport != nil {
                let batches = (document.blocks.count + Self.batchSize - 1) / Self.batchSize
                ForEach(0..<batches, id: \.self) { batch in
                    let start = batch * Self.batchSize
                    let end = min(document.blocks.count, start + Self.batchSize)
                    LazyVStack(alignment: .leading, spacing: MarkdownPaperLayout.blockSpacing) {
                        ForEach(start..<end, id: \.self) { index in row(index) }
                    }
                    .scrollTargetLayout()
                }
            } else {
                let end = MarkdownPaperLayout.snapshotEnd(document.blocks, from: firstBlock,
                    height: snapshotHeight, frames: snapshot?.frames ?? [:])
                ForEach(firstBlock..<end, id: \.self) { index in row(index) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tint(InkPalette.link)
    }

    @ViewBuilder
    private func row(_ index: Int) -> some View {
        let block = MarkdownBlockView(block: document.blocks[index], columnWidth: columnWidth,
                                      index: index, viewport: viewport, snapshot: snapshot)
            .padding(.top, MarkdownPaperLayout.headingSpace(before: index, in: document.blocks))
        if let viewport {
            block
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("markdown-viewport")) } action: {
                    viewport.frames[index] = $0
                }
                .onDisappear {
                    viewport.frames[index] = nil
                    viewport.horizontalOffsets[index] = nil
                }
                // End targets the final row by ID. Include the paper margin in
                // its target, outside the measured text and transition frame.
                .padding(.bottom, index == document.blocks.count - 1 ? MarkdownPaperLayout.insets.bottom : 0)
        } else {
            // Preserve space occupied by native scrollbars in the live reader.
            block.frame(height: snapshot?.frames[index]?.height, alignment: .top)
        }
    }
}

struct MarkdownBlockView: View {
    let block: MarkdownBlock
    var columnWidth = MarkdownPaperLayout.textWidth
    var index = 0
    var viewport: MarkdownViewport?
    var snapshot: MarkdownViewport?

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
            let widths = MarkdownTableLayout.widths(for: table, available: columnWidth)
            overflow { MarkdownTableView(table: table, widths: widths) }
        case let .list(list):
            MarkdownListView(list: list)
        }
    }

    private func heading(level: Int, text: AttributedString) -> some View {
        MarkdownInlineText.text(text, font: headingFont(level))
            .lineSpacing(MarkdownPaperLayout.compactLineSpacing)
            .frame(maxWidth: .infinity, alignment: .leading)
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
            .lineSpacing(MarkdownPaperLayout.proseLineSpacing)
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
                if viewport != nil { CopyCodeButton(code: code) }
                else if snapshot != nil { Text(Copy.Navigation.copyCode) }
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
                    .lineSpacing(MarkdownPaperLayout.compactLineSpacing)
                    .fixedSize(horizontal: true, vertical: true)
                    .padding(.horizontal, Spacing.md)
                    .padding(.top, Spacing.xs)
                    .padding(.bottom, Spacing.md)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DocumentPaperPalette.codeBackground)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
    }

    // ImageRenderer cannot draw a native scroll view. Replay its visible slice
    // on return, and keep the same vertical rhythm on the first-page cover.
    @ViewBuilder
    private func overflow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            content().fixedSize(horizontal: true, vertical: true)
            if let viewport {
                ScrollView(.horizontal) { content() }
                    .fixedSize(horizontal: false, vertical: true)
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        max(0, geometry.contentOffset.x)
                    } action: { _, offset in
                        viewport.horizontalOffsets[index] = offset
                    }
                    .onDisappear { viewport.horizontalOffsets[index] = nil }
            } else {
                content()
                    .fixedSize(horizontal: true, vertical: true)
                    .offset(x: -(snapshot?.horizontalOffsets[index] ?? 0))
                    .frame(width: columnWidth, alignment: .leading)
                    .clipped()
                    .padding(.bottom, NSScroller.preferredScrollerStyle == .legacy
                        ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0)
            }
        }
    }

    private func quote(_ text: AttributedString) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Rectangle()
                .fill(DocumentPaperPalette.rule)
                .frame(width: Spacing.xxs)
            MarkdownInlineText.text(text, font: Typography.documentBody)
                .foregroundStyle(Surface.textSecondary)
                .lineSpacing(MarkdownPaperLayout.proseLineSpacing)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct MarkdownListView: View {
    let list: MarkdownList

    var body: some View {
        let markerWidth = MarkdownPaperLayout.markerWidth(for: list)
        VStack(alignment: .leading, spacing: MarkdownPaperLayout.listSpacing) {
            ForEach(list.items.indices, id: \.self) { index in
                row(list.items[index], markerWidth: markerWidth)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ item: MarkdownListItem, markerWidth: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            marker(item)
                .fixedSize()
                .frame(width: markerWidth, alignment: list.isOrdered ? .trailing : .center)
            MarkdownInlineText.text(item.text, font: Typography.documentBody)
                .lineSpacing(Spacing.xs)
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

enum MarkdownTableLayout {
    // Give compact columns only what they need. Share the rest between prose
    // columns, keeping very wide tables horizontally scrollable.
    static func widths(for table: MarkdownTable, available: CGFloat) -> [CGFloat] {
        let font = NSFont.preferredFont(forTextStyle: .title3)
        func measure(_ text: AttributedString) -> CGFloat {
            let sample = String(text.characters.prefix(40)) as NSString
            return max(32, ceil(sample.size(withAttributes: [.font: font]).width) + 2)
        }
        var widths = table.header.map(measure)
        for row in table.rows.prefix(32) {
            for index in widths.indices where index < row.count {
                widths[index] = max(widths[index], measure(row[index]))
            }
        }
        var space = available - CGFloat(max(0, widths.count - 1)) * Spacing.lg
        let order = widths.indices.sorted { widths[$0] < widths[$1] }
        for (rank, index) in order.enumerated() {
            let share = floor(space / CGFloat(widths.count - rank))
            widths[index] = min(widths[index], max(96, share))
            space -= widths[index]
        }
        return widths
    }
}

private struct MarkdownTableView: View {
    let table: MarkdownTable
    let widths: [CGFloat]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            row(table.header, font: Typography.documentTableHeader)
            Rectangle().fill(DocumentPaperPalette.rule).frame(height: 1)
            ForEach(table.rows.indices, id: \.self) { index in
                row(table.rows[index], font: Typography.documentBody)
            }
        }
        .frame(width: widths.reduce(0, +) + CGFloat(max(0, widths.count - 1)) * Spacing.lg)
    }

    // Constrain the text before measuring row height, including all wrapped lines.
    private func row(_ cells: [AttributedString], font: Font) -> some View {
        HStack(alignment: .top, spacing: Spacing.lg) {
            ForEach(cells.indices, id: \.self) { index in
                let alignment = columnAlignment(index)
                MarkdownInlineText.text(cells[index], font: font)
                    .lineSpacing(MarkdownPaperLayout.compactLineSpacing)
                    .multilineTextAlignment(alignment.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: widths[index], alignment: alignment.frame)
            }
        }
    }

    private func columnAlignment(_ index: Int) -> (text: TextAlignment, frame: Alignment) {
        switch table.columns[index].alignment {
        case .leading: (.leading, .topLeading)
        case .center: (.center, .top)
        case .trailing: (.trailing, .topTrailing)
        }
    }
}

private struct CopyCodeButton: View {
    let code: String
    @State private var receipt: UUID?

    var body: some View {
        Button(receipt == nil ? Copy.Navigation.copyCode : Copy.Navigation.codeCopied) {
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
