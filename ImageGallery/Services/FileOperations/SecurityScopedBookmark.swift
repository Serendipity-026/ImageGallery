//
//  SecurityScopedBookmark.swift
//  ImageGallery
//
//  Security-scoped bookmark wrapper for sandboxed folder access.
//  The API creates bookmarks for user-selected folders, resolves them per call,
//  and pairs start/stop access around file-system work.
//

import Foundation
import os

/// Bookmark operation errors.
enum SecurityScopedBookmarkError: Error, Equatable {
    /// The user denied access or TCC denied it.
    case noPermission
    /// Bookmark data is corrupted or uses an unsupported format.
    case invalidData
    /// Bookmark resolves, but the URL moved and the user should choose it again.
    case stale(URL)
    /// Any other OS error.
    case unknown(String)
}

/// Security-scoped bookmark helper.
@MainActor
enum SecurityScopedBookmark {
    /// Creates bookmark data for a user-selected folder URL.
    static func create(url: URL) throws -> Data {
        do {
            return try url.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
        } catch let nsErr as NSError {
            Logger.app.error("Bookmark create failed for \(url.path, privacy: .private): \(nsErr.domain) \(nsErr.code)")
            // NSCocoaErrorDomain 257 = NSFileReadNoPermissionError
            if nsErr.domain == NSCocoaErrorDomain && nsErr.code == 257 {
                throw SecurityScopedBookmarkError.noPermission
            }
            throw SecurityScopedBookmarkError.unknown("\(nsErr.domain).\(nsErr.code)")
        }
    }

    /// Resolves bookmark data into a URL and stale flag.
    static func resolve(data: Data) throws -> (url: URL, isStale: Bool) {
        var isStale = false
        do {
            let url = try URL(
                resolvingBookmarkData: data,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            return (url, isStale)
        } catch let nsErr as NSError {
            Logger.app.error("Bookmark resolve failed: \(nsErr.domain) \(nsErr.code)")
            if nsErr.domain == NSCocoaErrorDomain && nsErr.code == 4 {
                // NSCocoaErrorDomain 4 = NSFileNoSuchFileError
                // Resource is gone, so the caller should clear the old bookmark.
                throw SecurityScopedBookmarkError.stale(URL(fileURLWithPath: "/"))
            }
            if nsErr.domain == NSCocoaErrorDomain && (nsErr.code == 257 || nsErr.code == 260) {
                // 257 = no permission, 260 = NSFileReadUnknownStringEncodingError / corrupted data.
                throw SecurityScopedBookmarkError.noPermission
            }
            throw SecurityScopedBookmarkError.invalidData
        }
    }

    /// Resolves the bookmark, starts security-scoped access, and always stops it.
    static func withAccess<T>(
        _ data: Data,
        _ body: (URL) throws -> T
    ) throws -> T {
        let (url, isStale) = try resolve(data: data)
        let didStart = url.startAccessingSecurityScopedResource()
        defer {
            if didStart {
                url.stopAccessingSecurityScopedResource()
            }
        }
        if isStale {
            throw SecurityScopedBookmarkError.stale(url)
        }
        return try body(url)
    }
}
