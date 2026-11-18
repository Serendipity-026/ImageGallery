//
//  ImageImporter+Pairing.swift
//  ImageGallery
//
//  RAW+JPEG pairing detection for import.
//
//  A camera often writes the same capture twice — one RAW master and one JPEG
//  preview sharing a basename (e.g. IMG_0001.CR2 + IMG_0001.JPG). These are one
//  logical photo, not two. The JPEG becomes the display master and the RAW is
//  archived alongside it, mirroring macOS Photos.
//

import Foundation

extension ImageImporter {
    /// A same-basename RAW+JPEG pair discovered in one import batch.
    struct RawJPEGPair: Sendable {
        /// The display master (JPEG).
        let jpegURL: URL
        /// The archived original (RAW).
        let rawURL: URL
    }

    /// Recognizes same-basename RAW+JPEG pairs.
    /// - Returns: the detected pairs and the set of RAW URLs that pair with a
    ///   JPEG (these RAW files are archived, not imported as independent photos).
    nonisolated static func detectRawJPEGPairs(in urls: [URL]) -> ([RawJPEGPair], Set<URL>) {
        // Group by case-insensitive basename so IMG_0001.CR2 and img_0001.jpg
        // pair even when a camera varies the case of one half.
        var byBasename: [String: [URL]] = [:]
        for url in urls {
            let basename = url.deletingPathExtension().lastPathComponent.lowercased()
            byBasename[basename, default: []].append(url)
        }

        let jpegExtensions: Set<String> = ["jpg", "jpeg"]
        var pairs: [RawJPEGPair] = []
        var pairedRAWURLs: Set<URL> = []

        for (_, group) in byBasename {
            guard group.count >= 2 else { continue }
            let jpegs = group.filter { jpegExtensions.contains($0.pathExtension.lowercased()) }
            let raws = group.filter { supportedRAWExtensions.contains($0.pathExtension.lowercased()) }
            guard let jpeg = jpegs.first, let raw = raws.first else { continue }
            pairs.append(RawJPEGPair(jpegURL: jpeg, rawURL: raw))
            pairedRAWURLs.insert(raw)
        }

        return (pairs, pairedRAWURLs)
    }
}
