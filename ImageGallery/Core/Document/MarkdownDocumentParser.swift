//
//  MarkdownDocumentParser.swift
//  ImageGallery
//
//  A small, dependency-free Markdown block parser for the document viewer.
//  It covers the subset the library actually stores: ATX/setext headings,
//  paragraphs, nested bullet/ordered lists with task checkboxes, fenced code,
//  block quotes, thematic breaks, pipe tables, and inline emphasis/code/links.
//  Rendering lives in MarkdownBlockView; this parser only builds the model.
//

import Foundation

nonisolated enum MarkdownDocumentParser {
    static func parse(_ source: String) -> MarkdownDocument {
        let normalized = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{FEFF}", with: "")
        let lines = normalized.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var index = 0

        while index < lines.count {
            if isBlank(lines[index]) {
                index += 1
                continue
            }
            if let fence = fenceMarker(lines[index]) {
                let result = parseFence(lines, from: index, marker: fence)
                blocks.append(.codeBlock(code: result.code, language: result.language))
                index = result.next
                continue
            }
            if let heading = atxHeading(lines[index]) {
                blocks.append(.heading(level: heading.level, text: inline(heading.text)))
                index += 1
                continue
            }
            if let header = tableHeader(lines, at: index) {
                let result = parseTable(lines, from: index, header: header)
                blocks.append(.table(result.table))
                index = result.next
                continue
            }
            let trimmed = lines[index].trimmingCharacters(in: .whitespaces)
            if isHorizontalRule(trimmed) {
                blocks.append(.horizontalRule)
                index += 1
                continue
            }
            if isQuoteLine(lines[index]) {
                let result = parseQuote(lines, from: index)
                blocks.append(.quote(inline(result.text)))
                index = result.next
                continue
            }
            if listItem(from: lines[index]) != nil {
                let result = parseList(lines, from: index)
                blocks.append(.list(result.list))
                index = result.next
                continue
            }

            let result = parseParagraph(lines, from: index)
            if let level = result.setextLevel {
                blocks.append(.heading(level: level, text: inline(result.text)))
            } else {
                blocks.append(.paragraph(inline(result.text)))
            }
            index = result.next
        }

        return MarkdownDocument(blocks: blocks)
    }

    // MARK: - Inline

    static func inline(_ source: String) -> AttributedString {
        let text = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return AttributedString("") }
        var options = AttributedString.MarkdownParsingOptions()
        options.interpretedSyntax = .inlineOnlyPreservingWhitespace
        options.failurePolicy = .returnPartiallyParsedIfPossible
        if let attributed = try? AttributedString(markdown: text, options: options) {
            return attributed
        }
        return AttributedString(text)
    }

    // MARK: - Blocks

    private struct Fence {
        let character: Character
        let count: Int
        let language: String?
    }

    private struct RawListItem {
        let indent: Int
        let level: Int
        let ordinal: Int?
        let checkbox: Bool?
        var content: String
    }

    private struct TableStart {
        let header: [String]
        let columns: [MarkdownTable.Column]
    }

    private static func parseFence(
        _ lines: [String],
        from start: Int,
        marker: Fence
    ) -> (code: String, language: String?, next: Int) {
        var code: [String] = []
        var index = start + 1
        while index < lines.count {
            if isClosingFence(lines[index], marker: marker) {
                index += 1
                break
            }
            code.append(lines[index])
            index += 1
        }
        return (code.joined(separator: "\n"), marker.language, index)
    }

    private static func parseParagraph(
        _ lines: [String],
        from start: Int
    ) -> (text: String, setextLevel: Int?, next: Int) {
        if start + 1 < lines.count,
           let level = setextLevel(lines[start + 1]) {
            return (lines[start].trimmingCharacters(in: .whitespaces), level, start + 2)
        }

        var parts: [String] = []
        var index = start
        while index < lines.count {
            if isBlank(lines[index]) { break }
            if index > start && startsBlock(lines[index]) { break }
            let raw = lines[index]
            let hardBreak = raw.hasSuffix("  ") || raw.hasSuffix("\\")
            var content = raw.trimmingCharacters(in: .whitespaces)
            if hardBreak && content.hasSuffix("\\") {
                content.removeLast()
                content = content.trimmingCharacters(in: .whitespaces)
            }
            parts.append(content)
            parts.append(hardBreak ? "\n" : " ")
            index += 1
        }

        var text = parts.joined()
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return (text, nil, index)
    }

    private static func parseQuote(
        _ lines: [String],
        from start: Int
    ) -> (text: String, next: Int) {
        var content: [String] = []
        var index = start
        while index < lines.count, isQuoteLine(lines[index]) {
            var rest = lines[index].drop { $0 == " " || $0 == "\t" }
            rest = rest.dropFirst()
            if rest.first == " " || rest.first == "\t" {
                rest = rest.dropFirst()
            }
            content.append(String(rest))
            index += 1
        }
        return (content.joined(separator: "\n"), index)
    }

    private static func parseList(
        _ lines: [String],
        from start: Int
    ) -> (list: MarkdownList, next: Int) {
        var entries: [RawListItem] = []
        var ordered = false
        var startNumber = 1
        var counters: [Int: Int] = [:]
        var index = start
        var isFirstItem = true

        while index < lines.count {
            if isBlank(lines[index]) {
                var lookahead = index + 1
                while lookahead < lines.count, isBlank(lines[lookahead]) { lookahead += 1 }
                guard lookahead < lines.count,
                      let next = listItem(from: lines[lookahead]),
                      next.isOrdered == ordered
                else { break }
                index = lookahead
                continue
            }

            guard let marker = listItem(from: lines[index]) else {
                if var last = entries.last,
                   leadingSpaces(in: lines[index]) > last.indent {
                    last.content += " " + lines[index].trimmingCharacters(in: .whitespaces)
                    entries[entries.count - 1] = last
                    index += 1
                    continue
                }
                break
            }

            if isFirstItem {
                ordered = marker.isOrdered
                startNumber = marker.number ?? 1
                isFirstItem = false
            }
            guard marker.isOrdered == ordered else { break }

            let level = min(6, marker.indent / 2)
            var ordinal: Int?
            if ordered {
                let base = level == 0 ? startNumber - 1 : 0
                let value = (counters[level] ?? base) + 1
                counters[level] = value
                for key in counters.keys where key > level {
                    counters[key] = nil
                }
                ordinal = value
            }

            var content = marker.content
            var checkbox: Bool?
            if let box = taskCheckbox(in: content) {
                checkbox = box.isChecked
                content = box.content
            }
            entries.append(
                RawListItem(
                    indent: marker.indent,
                    level: level,
                    ordinal: ordinal,
                    checkbox: checkbox,
                    content: content
                )
            )
            index += 1
        }

        let items = entries.map { entry in
            MarkdownListItem(
                level: entry.level,
                ordinal: entry.ordinal,
                checkbox: entry.checkbox,
                text: inline(entry.content)
            )
        }
        return (
            MarkdownList(isOrdered: ordered, startIndex: startNumber, items: items),
            index
        )
    }

    // MARK: - Tables

    private static func tableHeader(
        _ lines: [String],
        at index: Int
    ) -> TableStart? {
        guard index + 1 < lines.count else { return nil }
        // A pipe must appear on both lines; otherwise a setext underline such
        // as --- would be mistaken for a one-column table delimiter.
        guard lines[index].contains("|"), lines[index + 1].contains("|") else { return nil }
        let header = tableCells(lines[index])
        let delimiter = tableCells(lines[index + 1])
        guard header.count >= 2, delimiter.count == header.count else { return nil }

        var columns: [MarkdownTable.Column] = []
        for cell in delimiter {
            guard let alignment = tableAlignment(cell) else { return nil }
            columns.append(MarkdownTable.Column(alignment: alignment))
        }
        return TableStart(header: header, columns: columns)
    }

    private static func parseTable(
        _ lines: [String],
        from start: Int,
        header: TableStart
    ) -> (table: MarkdownTable, next: Int) {
        var rows: [[AttributedString]] = []
        var index = start + 2
        while index < lines.count {
            let line = lines[index]
            if isBlank(line) || !line.contains("|") || startsBlock(line) { break }
            var cells = tableCells(line)
            if cells.count < header.header.count {
                cells.append(contentsOf: Array(repeating: "", count: header.header.count - cells.count))
            }
            if cells.count > header.header.count {
                cells = Array(cells.prefix(header.header.count))
            }
            rows.append(cells.map(inline))
            index += 1
        }

        let table = MarkdownTable(
            columns: header.columns,
            header: header.header.map(inline),
            rows: rows
        )
        return (table, index)
    }

    private static func tableCells(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|") { trimmed.removeLast() }
        return trimmed
            .split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func tableAlignment(_ cell: String) -> MarkdownTableAlignment? {
        var text = cell.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        var leading = false
        var trailing = false
        if text.hasPrefix(":") {
            leading = true
            text.removeFirst()
        }
        if text.hasSuffix(":") {
            trailing = true
            text.removeLast()
        }
        guard !text.isEmpty, text.allSatisfy({ $0 == "-" }) else { return nil }
        if leading && trailing { return .center }
        if trailing { return .trailing }
        return .leading
    }

    // MARK: - Line classification

    private static func isBlank(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static func startsBlock(_ line: String) -> Bool {
        if isBlank(line) { return true }
        if fenceMarker(line) != nil { return true }
        if atxHeading(line) != nil { return true }
        if isQuoteLine(line) { return true }
        if listItem(from: line) != nil { return true }
        if isHorizontalRule(line.trimmingCharacters(in: .whitespaces)) { return true }
        return false
    }

    private static func fenceMarker(_ line: String) -> Fence? {
        let backtick: Character = "\u{0060}"
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first, first == backtick || first == "~" else { return nil }
        let count = trimmed.prefix(while: { $0 == first }).count
        guard count >= 3 else { return nil }
        let info = String(trimmed.dropFirst(count)).trimmingCharacters(in: .whitespaces)
        if first == backtick && info.contains(backtick) { return nil }
        let language = info.split(separator: " ", omittingEmptySubsequences: true).first.map(String.init)
        return Fence(character: first, count: count, language: language)
    }

    private static func isClosingFence(_ line: String, marker: Fence) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              trimmed.allSatisfy({ $0 == marker.character })
        else { return false }
        return trimmed.count >= marker.count
    }

    private static func atxHeading(_ line: String) -> (level: Int, text: String)? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first, first == "#" else { return nil }
        let hashes = trimmed.prefix(while: { $0 == "#" }).count
        guard hashes <= 6 else { return nil }
        let after = trimmed.dropFirst(hashes)
        guard after.isEmpty || after.first == " " || after.first == "\t" else { return nil }
        var text = String(after).trimmingCharacters(in: .whitespaces)
        if let range = text.range(of: #"\s+#+$"#, options: .regularExpression) {
            text.removeSubrange(range.lowerBound..<text.endIndex)
        }
        return (hashes, text.trimmingCharacters(in: .whitespaces))
    }

    private static func setextLevel(_ line: String) -> Int? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.allSatisfy({ $0 == "=" }) { return 1 }
        if trimmed.count >= 3, trimmed.allSatisfy({ $0 == "-" }) { return 2 }
        return nil
    }

    private static func isHorizontalRule(_ trimmed: String) -> Bool {
        guard let first = trimmed.first, "*-_".contains(first) else { return false }
        let compact = trimmed.filter { $0 != " " && $0 != "\t" }
        guard compact.count >= 3, compact.allSatisfy({ $0 == first }) else { return false }
        return true
    }

    private static func isQuoteLine(_ line: String) -> Bool {
        line.drop { $0 == " " || $0 == "\t" }.first == ">"
    }

    private struct ListMarker {
        let indent: Int
        let isOrdered: Bool
        let number: Int?
        let content: String
    }

    private static func listItem(from line: String) -> ListMarker? {
        let indent = leadingSpaces(in: line)
        var rest = line.drop { $0 == " " || $0 == "\t" }
        guard let first = rest.first else { return nil }

        if first == "-" || first == "*" || first == "+" {
            let after = rest.dropFirst()
            guard let separator = after.first, separator == " " || separator == "\t" else { return nil }
            let content = String(after).trimmingCharacters(in: .whitespaces)
            return ListMarker(indent: indent, isOrdered: false, number: nil, content: content)
        }

        var digits = ""
        while let character = rest.first, character.isNumber, digits.count < 10 {
            digits.append(character)
            rest = rest.dropFirst()
        }
        guard !digits.isEmpty, let number = Int(digits) else { return nil }
        guard let separator = rest.first, separator == "." || separator == ")" else { return nil }
        rest = rest.dropFirst()
        guard let space = rest.first, space == " " || space == "\t" else { return nil }
        let content = String(rest).trimmingCharacters(in: .whitespaces)
        return ListMarker(indent: indent, isOrdered: true, number: number, content: content)
    }

    private static func leadingSpaces(in line: String) -> Int {
        var spaces = 0
        for character in line {
            if character == " " {
                spaces += 1
            } else if character == "\t" {
                spaces += 4
            } else {
                break
            }
        }
        return spaces
    }

    private static func taskCheckbox(in content: String) -> (isChecked: Bool, content: String)? {
        let characters = Array(content.prefix(3))
        guard characters.count == 3, characters[0] == "[", characters[2] == "]" else { return nil }
        let mark = characters[1]
        guard mark == " " || mark == "x" || mark == "X" else { return nil }
        var rest = content.dropFirst(3)
        if rest.first == " " || rest.first == "\t" {
            rest = rest.dropFirst()
        }
        return (mark != " ", String(rest))
    }
}