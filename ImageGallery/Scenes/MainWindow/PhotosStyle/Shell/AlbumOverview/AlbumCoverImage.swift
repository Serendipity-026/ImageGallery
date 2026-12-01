//
//  AlbumCoverImage.swift
//  ImageGallery
//
//  Album card cover rendering, including media-kind placeholders and a
//  source identity that survives file re-linking.
//

import AppKit
import Foundation
import SwiftUI

enum AlbumOverviewLayout {
    /// Reserve a common label line so mixed album-name lengths never change
    /// card height or make the grid feel uneven.
    static let titleHeight: CGFloat = 20
}

struct AlbumCoverImage: View {
    /// Cover thumbnails render at one fixed pixel size. The overview card is
    /// small and square, so a dedicated size keeps the cache key stable across
    /// card reuse instead of varying with the adaptive grid column width.
    /// `CGFloat`, matching both `ThumbnailCache.bestAvailablePreview` and
    /// `ImageLoader.loadImageAsync` — as `Int` it rejected every call site.
    private static let coverPixelSize: CGFloat = 440

    let photo: Photo?
    @State private var image: NSImage?
    @State private var renderedSource: AlbumCoverImageSource?

    var body: some View {
        ZStack {
            if let displayedImage {
                Image(nsImage: displayedImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(nsColor: .controlBackgroundColor)
                Image(systemName: coverSymbol)
                    .font(Typography.sectionIcon)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .task(id: source) { await loadCover() }
        .accessibilityHidden(true)
    }

    /// Loads the cover rendition for the current source. Extracted from the
    /// view builder so the `.task` closure stays a single statement and the
    /// loading rules stay readable.
    private func loadCover() async {
        guard let photo else {
            renderedSource = nil
            image = nil
            return
        }
        let source = AlbumCoverImageSource(photo: photo)
        let kind = LibraryMediaKind.candidate(for: photo.fileURL)
        if kind == .video {
            renderedSource = source
            image = nil
            let frame = await VideoThumbnailGenerator.image(at: photo.fileURL, maxPixelSize: Self.coverPixelSize)
            guard !Task.isCancelled, renderedSource == source else { return }
            image = frame
            return
        }
        if kind == .document {
            renderedSource = source
            image = nil
            let thumbnail = await DocumentThumbnailGenerator.image(
                at: photo.fileURL,
                maxPixelSize: Self.coverPixelSize
            )
            guard !Task.isCancelled, renderedSource == source else { return }
            image = thumbnail
            return
        }
        if kind != .image {
            renderedSource = source
            image = nil
            return
        }
        // A card may retain its view state while its cover changes. Show
        // only a rendition that belongs to the incoming cover, never the
        // prior album's image while the next decode is still in flight.
        let preview = ThumbnailCache.shared.bestAvailablePreview(
            url: photo.fileURL,
            targetPixelSize: Self.coverPixelSize
        )
        renderedSource = source
        image = preview
        let loaded = await ImageLoader.loadImageAsync(at: photo.fileURL, maxPixelSize: Self.coverPixelSize)
        guard !Task.isCancelled, renderedSource == source else { return }
        image = loaded
    }

    private var coverSymbol: String {
        guard let photo else { return "photo.on.rectangle.angled" }
        switch LibraryMediaKind.candidate(for: photo.fileURL) {
        case .video: return "film"
        case .audio: return "waveform"
        case .document: return "doc.text"
        default: return "photo.on.rectangle.angled"
        }
    }

    private var displayedImage: NSImage? {
        guard let photo, let source else { return nil }
        if renderedSource == source {
            return image
        }
        // The body can update one pass before the replacement task starts.
        // A matching cache entry is safe to show synchronously; otherwise the
        // neutral placeholder keeps the card's subject truthful.
        return ThumbnailCache.shared.bestAvailablePreview(
            url: photo.fileURL,
            targetPixelSize: Self.coverPixelSize
        )
    }

    private var source: AlbumCoverImageSource? {
        photo.map(AlbumCoverImageSource.init)
    }
}

/// A cover record can keep its database identity while a missing file is
/// re-linked. The rendering identity must therefore include the source URL,
/// not only the record ID.
struct AlbumCoverImageSource: Equatable {
    let photoID: UUID
    let fileURL: URL

    init(photo: Photo) {
        photoID = photo.id
        fileURL = photo.fileURL
    }
}
