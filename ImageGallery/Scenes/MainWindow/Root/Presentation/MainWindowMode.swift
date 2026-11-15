//
//  MainWindowMode.swift
//  ImageGallery
//
//  A single derived presentation mode for the main window. The underlying
//  navigation fields remain the source of truth; this value only normalizes
//  them for content, title, and toolbar routing.
//

import Foundation

enum MainWindowContentMode: Equatable {
    case library
    case viewer
}

enum MainWindowToolbarMode: Equatable {
    case library
    case viewer
    case recycleBinViewer
    case recycleBin
}

enum MainWindowMode: Equatable {
    case library(title: String)
    case viewer(dateText: String, position: Int, total: Int, context: ViewerPresentationContext)
    case recycleBin

    static func resolve(
        sidebarSelection: SidebarSelection?,
        libraryTitle: String,
        immersivePhotoID: UUID?,
        immersiveDateText: String?,
        immersiveIndex: Int,
        visiblePhotoCount: Int
    ) -> Self {
        // Viewer presentation takes precedence over the library subsection it
        // was opened from, including Recently Deleted.
        if immersivePhotoID != nil {
            return .viewer(
                dateText: immersiveDateText ?? libraryTitle,
                position: max(0, immersiveIndex) + 1,
                total: max(0, visiblePhotoCount),
                context: sidebarSelection == .recentlyDeleted ? .recentlyDeleted : .library
            )
        }

        if case .recentlyDeleted = sidebarSelection {
            return .recycleBin
        }

        return .library(title: libraryTitle)
    }

    var contentMode: MainWindowContentMode {
        switch self {
        case .library, .recycleBin:
            return .library
        case .viewer:
            return .viewer
        }
    }

    var toolbarMode: MainWindowToolbarMode {
        switch self {
        case .library:
            return .library
        case .viewer(_, _, _, let context):
            return context == .recentlyDeleted ? .recycleBinViewer : .viewer
        case .recycleBin:
            return .recycleBin
        }
    }

    var title: String {
        switch self {
        case .library(let title):
            return title
        case .viewer(let dateText, let position, let total, _):
            return "\(dateText) · \(position) / \(total)"
        case .recycleBin:
            return Term.recycleBin
        }
    }
}
