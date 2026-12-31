//
//  SettingsView+Types.swift
//  ImageGallery
//
//  Shared settings metrics, links, and categories.

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum SettingsControlAvailability {
    static func gridThumbnailControlsEnabled(for viewMode: ViewMode) -> Bool {
        viewMode == .grid
    }
}

enum SettingsLinks {
    static let projectHomepage = "https://github.com/fighter-99/ImageGalleryXcode"
    static let helpDocs = "https://github.com/fighter-99/ImageGalleryXcode#readme"
    static let issueTracker = "https://github.com/fighter-99/ImageGalleryXcode/issues"
}
