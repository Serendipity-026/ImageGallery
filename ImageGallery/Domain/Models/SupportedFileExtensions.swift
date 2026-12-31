//
//  SupportedFileExtensions.swift
//  ImageGallery
//
//  Single source of truth for the file extensions the app imports and browses.
//  Every layer (Domain, Presentation, Features) reads these sets instead of
//  keeping its own copy; content validation still happens at import time.
//

import Foundation

nonisolated enum SupportedFileExtensions {
    /// RAW formats recognized for RAW+JPEG pairing. Each is also admitted as an
    /// importable image type below. Extensions whose `UTType` does not conform
    /// to `.image` (e.g. Sigma x3f, Mamiya mef, Kodak kdc) are deliberately
    /// omitted — `ImageContentValidator` would reject them anyway.
    static let rawImages: Set<String> = [
        "cr2", "cr3", "nef", "nrw", "arw", "raf", "orf", "rw2", "pef", "dng",
        "srw", "3fr", "erf", "iiq", "dcr", "rwl"
    ]

    static let images: Set<String> = Set([
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]).union(rawImages)

    static let media: Set<String> = ["mov", "mp4", "m4v", "mp3", "m4a", "wav", "aif", "aiff", "aac"]

    static let documents: Set<String> = ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pdf", "md", "markdown", "webloc"]

    static let all: Set<String> = images.union(media).union(documents)
}
