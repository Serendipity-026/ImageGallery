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
        f.allowedUnits = [.useBytes, .useKB, .useMB, .useGB, .useTB]
        f.zeroPadsFractionDigits = false
        f.countStyle = .file
        return f
    }()

    /// Returns a localized byte count with a unit appropriate to its size.
    static func format(_ size: Int64) -> String {
        byteFormatter.string(fromByteCount: size)
    }
}
