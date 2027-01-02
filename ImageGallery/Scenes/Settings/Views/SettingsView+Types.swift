//
//  SettingsView+Types.swift
//  ImageGallery
//
//  Shared settings metrics, links, and categories.

import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

enum SettingsControlAvailability {
    static func gridThumbnailControlsEnabled(for viewMode: ViewMode) -> Bool {
        viewMode == .grid
    }
}

enum SettingsLinks {
    static let projectHomepage = "https://github.com/Serendipity-026/ImageGallery"
    static let helpDocs = "https://github.com/Serendipity-026/ImageGallery#readme"
    static let issueTracker = "https://github.com/Serendipity-026/ImageGallery/issues"
}
