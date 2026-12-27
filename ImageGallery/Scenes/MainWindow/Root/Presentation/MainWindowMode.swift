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
    case viewer(filename: String, position: Int, total: Int, context: ViewerPresentationContext)
    case recycleBin

    static func resolve(
        sidebarSelection: SidebarSelection?,
        libraryTitle: String,
        immersivePhotoID: UUID?,
        viewerFilename: String?,
        immersiveIndex: Int,
        viewerItemCount: Int
    ) -> Self {
        // Viewer presentation takes precedence over the library subsection it
        // was opened from, including Recently Deleted.
        if immersivePhotoID != nil {
            return .viewer(
                filename: viewerFilename ?? libraryTitle,
                position: (0..<max(0, viewerItemCount)).contains(immersiveIndex) ? immersiveIndex + 1 : 0,
                total: max(0, viewerItemCount),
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
        case .viewer(let filename, let position, let total, _):
            guard position > 0 else { return filename }
            return "\(filename) · \(position) / \(total)"
        case .recycleBin:
            return Term.recycleBin
        }
    }
}
