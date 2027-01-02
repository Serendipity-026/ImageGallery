//
//  ExternalMediaOpener.swift
//  ImageGallery
//
//  Opens managed audio/video files with the user's default application.
//

import AppKit
import Foundation

/// Opens managed audio/video files through the user's default application.
@MainActor
struct ExternalMediaOpener {
    enum Failure: Error, Equatable {
        case missingFile
        case noApplication
        case invalidLink
    }

    var exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    var open: (URL) -> Bool = { NSWorkspace.shared.open($0) }

    func openFile(at url: URL) -> Result<Void, Failure> {
        guard url.isFileURL, exists(url) else { return .failure(.missingFile) }
        guard open(url) else { return .failure(.noApplication) }
        return .success(())
    }

    func openWebLocation(at url: URL) -> Result<Void, Failure> {
        guard url.isFileURL, exists(url) else { return .failure(.missingFile) }
        guard let destination = try? MediaFileValidator.webLinkURL(at: url) else { return .failure(.invalidLink) }
        guard open(destination) else { return .failure(.noApplication) }
        return .success(())
    }
}
