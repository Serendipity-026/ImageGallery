//
//  MarkdownDocumentParser+Lines.swift
//  ImageGallery
//
//  Line classification shared by block and table parsing: blank lines,
//  fences, headings, quotes, list items and task checkboxes.
//

import Foundation

nonisolated extension MarkdownDocumentParser {
    // MARK: - Line classification

    static func isBlank(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).isEmpty
    }

    static func startsBlock(_ line: String) -> Bool {
        if isBlank(line) { return true }
        if fenceMarker(line) != nil { return true }
        if atxHeading(line) != nil { return true }
        if isQuoteLine(line) { return true }
        if listItem(from: line) != nil { return true }
        if isHorizontalRule(line.trimmingCharacters(in: .whitespaces)) { return true }
        return false
    }

    static func fenceMarker(_ line: String) -> Fence? {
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

    static func isClosingFence(_ line: String, marker: Fence) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              trimmed.allSatisfy({ $0 == marker.character })
        else { return false }
        return trimmed.count >= marker.count
    }

    static func atxHeading(_ line: String) -> (level: Int, text: String)? {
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

    static func setextLevel(_ line: String) -> Int? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.allSatisfy({ $0 == "=" }) { return 1 }
        if trimmed.count >= 3, trimmed.allSatisfy({ $0 == "-" }) { return 2 }
        return nil
    }

    static func isHorizontalRule(_ trimmed: String) -> Bool {
        guard let first = trimmed.first, "*-_".contains(first) else { return false }
        let compact = trimmed.filter { $0 != " " && $0 != "\t" }
        guard compact.count >= 3, compact.allSatisfy({ $0 == first }) else { return false }
        return true
    }

    static func isQuoteLine(_ line: String) -> Bool {
        line.drop { $0 == " " || $0 == "\t" }.first == ">"
    }

    struct ListMarker {
        let indent: Int
        let isOrdered: Bool
        let number: Int?
        let content: String
    }

    static func listItem(from line: String) -> ListMarker? {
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

    static func leadingSpaces(in line: String) -> Int {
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

    static func taskCheckbox(in content: String) -> (isChecked: Bool, content: String)? {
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
