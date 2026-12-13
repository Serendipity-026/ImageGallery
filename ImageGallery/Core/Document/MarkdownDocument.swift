//
//  MarkdownDocument.swift
//  ImageGallery
//
//  Block model for the in-app Markdown paper renderer. Documents are parsed
//  once into immutable blocks (see MarkdownDocumentParser) so the viewer can
//  render a page with SwiftUI instead of asking Quick Look for a square sheet.
//

import Foundation

struct MarkdownDocument: Equatable, Sendable {
    var blocks: [MarkdownBlock]
}

enum MarkdownBlock: Equatable, Sendable {
    case heading(level: Int, text: AttributedString)
    case paragraph(AttributedString)
    case codeBlock(code: String, language: String?)
    case quote(AttributedString)
    case horizontalRule
    case table(MarkdownTable)
    case list(MarkdownList)
}

struct MarkdownList: Equatable, Sendable {
    var isOrdered: Bool
    var startIndex: Int
    var items: [MarkdownListItem]
}

struct MarkdownListItem: Equatable, Sendable {
    /// Indentation level derived from leading spaces (two spaces per level).
    var level: Int
    /// Sequential number for ordered lists; nil for bullet lists.
    var ordinal: Int?
    /// Task-list state when the item starts with an unchecked or checked box.
    var checkbox: Bool?
    var text: AttributedString
}

struct MarkdownTable: Equatable, Sendable {
    struct Column: Equatable, Sendable {
        var alignment: MarkdownTableAlignment
    }

    var columns: [Column]
    var header: [AttributedString]
    var rows: [[AttributedString]]
}

nonisolated enum MarkdownTableAlignment: Equatable, Sendable {
    case leading
    case center
    case trailing
}
