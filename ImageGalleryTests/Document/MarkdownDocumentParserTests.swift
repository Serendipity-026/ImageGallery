//
//  MarkdownDocumentParserTests.swift
//  ImageGalleryTests
//
//  Block-level coverage for the in-app Markdown paper renderer. These tests
//  keep the parser honest without depending on any renderer snapshot.
//

import CoreGraphics
import Foundation
import Testing

@testable import ImageGallery

@Suite("Markdown document parser")
struct MarkdownDocumentParserTests {
    @Test func atxHeadingsBecomeHeadingBlocks() {
        let document = MarkdownDocumentParser.parse("# 标题\n\n## 二级 ##\n")

        #expect(document.blocks.count == 2)
        if case let .heading(level, text) = document.blocks[0] {
            #expect(level == 1)
            #expect(String(text.characters) == "标题")
        } else {
            Issue.record("first block is not a heading")
        }
        if case let .heading(level, text) = document.blocks[1] {
            #expect(level == 2)
            #expect(String(text.characters) == "二级")
        } else {
            Issue.record("second block is not a heading")
        }
    }

    @Test func setextHeadingsAreRecognized() {
        let document = MarkdownDocumentParser.parse("大标题\n===\n\n次级标题\n---\n")

        #expect(document.blocks.count == 2)
        if case let .heading(level, _) = document.blocks[0] {
            #expect(level == 1)
        } else {
            Issue.record("setext level one heading missing")
        }
        if case let .heading(level, _) = document.blocks[1] {
            #expect(level == 2)
        } else {
            Issue.record("setext level two heading missing")
        }
    }

    @Test func softBreakJoinsParagraphAndHardBreakPreservesNewline() {
        let soft = MarkdownDocumentParser.parse("第一行\n第二行\n")
        #expect(soft.blocks.count == 1)
        if case let .paragraph(text) = soft.blocks[0] {
            #expect(String(text.characters) == "第一行 第二行")
        } else {
            Issue.record("soft break paragraph missing")
        }

        let hard = MarkdownDocumentParser.parse("第一行  \n第二行\n")
        if case let .paragraph(text) = hard.blocks[0] {
            #expect(String(text.characters).contains("\n"))
        } else {
            Issue.record("hard break paragraph missing")
        }
    }

    @Test func nestedBulletListKeepsIndentLevels() {
        let document = MarkdownDocumentParser.parse("- 甲\n  - 乙\n- 丙\n")

        guard case let .list(list) = document.blocks.first else {
            Issue.record("nested list missing")
            return
        }
        #expect(list.isOrdered == false)
        #expect(list.items.map(\.level) == [0, 1, 0])
        #expect(list.items.map { String($0.text.characters) } == ["甲", "乙", "丙"])
    }

    @Test func orderedListKeepsStartAndOrdinals() {
        let document = MarkdownDocumentParser.parse("3. 三\n4. 四\n")

        guard case let .list(list) = document.blocks.first else {
            Issue.record("ordered list missing")
            return
        }
        #expect(list.isOrdered)
        #expect(list.startIndex == 3)
        #expect(list.items.map(\.ordinal) == [3, 4])
    }

    @Test func taskListCheckboxesAreParsed() {
        let document = MarkdownDocumentParser.parse("- [ ] 待办\n- [x] 完成\n")

        guard case let .list(list) = document.blocks.first else {
            Issue.record("task list missing")
            return
        }
        #expect(list.items.map(\.checkbox) == [false, true])
        #expect(list.items.map { String($0.text.characters) } == ["待办", "完成"])
    }

    @Test func fencedCodeBlockKeepsCodeAndLanguage() {
        let fence = String(repeating: "\u{0060}", count: 3)
        let source = fence + "swift\nlet value = 1\nprint(value)\n" + fence + "\n"
        let document = MarkdownDocumentParser.parse(source)

        guard case let .codeBlock(code, language) = document.blocks.first else {
            Issue.record("code block missing")
            return
        }
        #expect(code == "let value = 1\nprint(value)")
        #expect(language == "swift")
    }

    @Test func quoteAndThematicBreakAreSeparateBlocks() {
        let document = MarkdownDocumentParser.parse("> 引用内容\n> 第二行\n\n---\n")

        #expect(document.blocks.count == 2)
        if case let .quote(text) = document.blocks[0] {
            #expect(String(text.characters).contains("引用内容"))
        } else {
            Issue.record("quote block missing")
        }
        if case .horizontalRule = document.blocks[1] {
            // expected
        } else {
            Issue.record("thematic break missing")
        }
    }

    @Test func pipeTableKeepsAlignmentAndRows() {
        let document = MarkdownDocumentParser.parse("| 名称 | 数量 |\n| --- | ---: |\n| 甲 | 1 |\n| 乙 | 22 |\n")

        guard case let .table(table) = document.blocks.first else {
            Issue.record("table missing")
            return
        }
        #expect(table.columns.map(\.alignment) == [.leading, .trailing])
        #expect(table.header.map { String($0.characters) } == ["名称", "数量"])
        #expect(table.rows.count == 2)
        #expect(table.rows[1].map { String($0.characters) } == ["乙", "22"])
    }

    @Test func crlfAndEmptySourcesAreHandled() {
        let document = MarkdownDocumentParser.parse("\r\n# 标题\r\n\r\n正文\r\n")
        #expect(document.blocks.count == 2)

        #expect(MarkdownDocumentParser.parse("").blocks.isEmpty)
        #expect(MarkdownDocumentParser.parse("   \n\n").blocks.isEmpty)
    }

    @Test func inlineParsingResolvesBoldCodeAndLink() {
        let marker = "\u{0060}"
        let attributed = MarkdownDocumentParser.inline(
            "**粗体** " + marker + "代码" + marker + " [站点](https://example.com)"
        )

        var sawBold = false
        var sawCode = false
        var sawLink = false
        for run in attributed.runs {
            if run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
                sawBold = true
            }
            if run.inlinePresentationIntent?.contains(.code) == true {
                sawCode = true
            }
            if let link = run.link, link.absoluteString == "https://example.com" {
                sawLink = true
            }
        }
        #expect(sawBold)
        #expect(sawCode)
        #expect(sawLink)
    }
}

@MainActor
struct MarkdownRevisionTests {
    @Test func replacingOrRemovingFileDoesNotReplayCachedText() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".md")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = MarkdownDocumentStore.shared
        try Data("# Old".utf8).write(to: url)
        let original = await store.entry(for: url)
        let old = try #require(original)
        try Data("# New".utf8).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: old.revision.modified], ofItemAtPath: url.path)
        let replaced = await store.entry(for: url)
        #expect(replaced?.revision != old.revision)
        #expect(replaced?.document == MarkdownDocumentParser.parse("# New"))
        try FileManager.default.removeItem(at: url)
        let missing = await store.entry(for: url)
        #expect(missing == nil)
    }

    @Test func cacheBoundsBytesAndAttributedContentIndependently() throws {
        let urls = (0..<3).map { _ in FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".md") }
        defer { for url in urls { try? FileManager.default.removeItem(at: url) } }
        var cache = MarkdownDocumentStore.Cache()
        func entry(_ text: String, _ url: URL) throws -> MarkdownDocumentStore.Entry {
            try Data(text.utf8).write(to: url)
            return .init(revision: try #require(MarkdownDocumentStore.Revision(url)),
                         document: MarkdownDocumentParser.parse(text))
        }
        let list = try entry("- a\n- b", urls[0])
        let table = try entry("| A | B |\n| --- | --- |\n| x | y |", urls[1])
        let large = try entry(String(repeating: "x", count: 1024), urls[2])
        #expect(list.units == 2)
        #expect(table.units == 4)
        cache.unitLimit = 5
        cache[urls[0]] = list
        cache[urls[1]] = table
        #expect(cache[urls[0]] == nil)
        #expect(cache[urls[1]] != nil)
        cache.byteLimit = 1024
        cache[urls[2]] = large
        #expect(cache[urls[1]] == nil)
        #expect(cache[urls[2]] != nil)
        cache[urls[2]] = try entry(String(repeating: "x", count: 1025), urls[2])
        #expect(cache[urls[2]] == nil)
    }

    @Test func tallBlockAnchorIsBoundedAndTracksTheViewport() {
        let frame = CGRect(x: 0, y: -1200, width: 408, height: 2800)
        #expect(MarkdownViewport.anchor(for: frame, height: 400) == 0.5)
        #expect(MarkdownViewport.anchor(for: frame, height: 2800) == 0)
        #expect(MarkdownViewport.anchor(for: frame.offsetBy(dx: 0, dy: -1500), height: 400) == 1)
    }
}

@MainActor
struct ReadingRenderBaselineTests {
    @Test func markdownCoversFitEveryGridTier() throws {
        let document = MarkdownDocumentParser.parse("# Heading\n\nA short paragraph.")
        for size in [256, 512, 1024] {
            let cover = try #require(MarkdownPageThumbnailRenderer.render(
                document: document, maxPixelSize: CGFloat(size)
            ))
            #expect(cover.height == size)
            #expect(cover.width == Int((CGFloat(size) * DocumentPageMetrics.portraitAspect).rounded()))
        }
    }

    @Test func realDocumentCosts() throws {
        let url = try #require(TestPaths.featureGuide)
        let source = try String(contentsOf: url, encoding: .utf8)
        let pdf = URL(fileURLWithPath: "/System/Library/ProductDocuments/ProductGuides/ENERGY STAR.pdf")
        let hasPDF = FileManager.default.isReadableFile(atPath: pdf.path)
        for sample in 0..<6 {
            let start = ContinuousClock.now
            let document = MarkdownDocumentParser.parse(source)
            let parsed = ContinuousClock.now
            let cover = MarkdownPageThumbnailRenderer.render(document: document, maxPixelSize: 512)
            let rendered = ContinuousClock.now
            let page = hasPDF ? DocumentThumbnailGenerator.pdfCover(at: pdf, longestEdge: 512) : nil
            let end = ContinuousClock.now
            #expect(cover != nil)
            #expect(!hasPDF || page != nil)
            print("ReadingCosts sample=\(sample) blocks=\(document.blocks.count) parse=\(start.duration(to: parsed)) cover=\(parsed.duration(to: rendered)) pdf=\(hasPDF ? String(describing: rendered.duration(to: end)) : "unavailable")")
        }
    }
}
