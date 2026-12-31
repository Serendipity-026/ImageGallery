//
//  IconNames.swift
//  DesignTokens
//
//  Centralized SF Symbol names shared across files. Low-frequency symbols that
//  are used at a single call site stay as literals there.
//

import Foundation

// MARK: - Icon Names

nonisolated enum IconNames {
    static let fitWindow = "arrow.up.left.and.down.right.magnifyingglass"
    static let joinAlbum = "rectangle.stack.badge.plus"

    static func mediaPlaceholder(for url: URL, image: String = photo) -> String {
        switch LibraryMediaKind.candidate(for: url) {
        case .video: "film"
        case .audio: "waveform"
        case .document: "doc.text"
        case .webLink: "globe"
        case .image, nil: image
        }
    }

    // MARK: Library structure
    static let folder = "folder"
    static let trash = "trash"
    static let tag = "tag"
    static let photo = "photo"
    static let photoOnRectangleAngled = "photo.on.rectangle.angled"
    static let docOnDoc = "doc.on.doc"
    static let folderBadgePlus = "folder.badge.plus"
    static let tray = "tray"

    // MARK: Transfer
    static let squareAndArrowDown = "square.and.arrow.down"
    static let squareAndArrowUp = "square.and.arrow.up"
    static let arrowUpForwardApp = "arrow.up.forward.app"

    // MARK: Confirmation and dismissal
    static let checkmark = "checkmark"
    static let xmark = "xmark"
    static let xmarkCircle = "xmark.circle"
    static let exclamationmarkTriangle = "exclamationmark.triangle"
    static let exclamationmarkTriangleFill = "exclamationmark.triangle.fill"

    // MARK: Deletion
    static let trashFill = "trash.fill"
    static let trashSlash = "trash.slash"

    // MARK: Undo and rotation
    static let arrowUturnBackward = "arrow.uturn.backward"
    static let arrowUturnForward = "arrow.uturn.forward"
    static let rotateLeft = "rotate.left"
    static let rotateRight = "rotate.right"
    static let arrowClockwise = "arrow.clockwise"

    // MARK: Navigation and disclosure
    static let chevronLeft = "chevron.left"
    static let chevronRight = "chevron.right"
    static let arrowLeft = "arrow.left"
    static let arrowRight = "arrow.right"
    static let arrowUpArrowDown = "arrow.up.arrow.down"
    static let arrowUpLeftArrowDownRight = "arrow.up.left.and.arrow.down.right"
    static let sidebarLeading = "sidebar.leading"
    static let sidebarRight = "sidebar.right"

    // MARK: Toolbar controls
    static let line3HorizontalDecreaseCircle = "line.3.horizontal.decrease.circle"
    static let squareGrid2x2 = "square.grid.2x2"
    static let listBullet = "list.bullet"
    static let squareFill = "square.fill"
    static let plusMagnifyingglass = "plus.magnifyingglass"
    static let minusMagnifyingglass = "minus.magnifyingglass"

    // MARK: Rating
    static let star = "star"
    static let starFill = "star.fill"
    static let heart = "heart"

    // MARK: Metadata and info
    static let infoCircle = "info.circle"
    static let clock = "clock"
    static let clockArrowCirclepath = "clock.arrow.circlepath"
    static let textformat = "textformat"

    // MARK: Actions
    static let pencil = "pencil"
    static let pencilTip = "pencil.tip"
    static let eye = "eye"
    static let highlighter = "highlighter"
    static let eraser = "eraser"
    static let sparkles = "sparkles"
}
