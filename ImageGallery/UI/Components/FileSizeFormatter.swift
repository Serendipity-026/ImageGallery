//
//  FileSizeFormatter.swift
//  ImageGallery
//
//  Shared file-size formatting helper for UI surfaces.
//

import Foundation

/// Formats raw byte counts consistently across the app.
enum FileSizeFormatter {
    /// Cached formatter avoids recreating locale-aware ByteCountFormatter instances.
    private static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useMB, .useKB]
        f.countStyle = .file
        return f
    }()

    /// Returns a localized KB/MB file-size string.
    static func format(_ size: Int64) -> String {
        byteFormatter.string(fromByteCount: size)
    }
}
