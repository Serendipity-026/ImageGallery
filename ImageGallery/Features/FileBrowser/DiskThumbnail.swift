import SwiftUI
import UniformTypeIdentifiers

extension DiskItem {
    var kind: LibraryMediaKind? { directory ? nil : LibraryMediaKind.candidate(for: url) }

    var format: String {
        if directory { return Copy.Library.diskBrowserKindFolder }
        return url.pathExtension.isEmpty ? Copy.Library.diskBrowserKindFile : url.pathExtension.uppercased()
    }

    func thumbnail(tier: CGFloat) async -> NSImage? {
        guard !directory, !Task.isCancelled else { return nil }
        ThumbnailCache.shared.validateExternalFile(url: url, modified: modified, size: size)
        let result = await renderThumbnail(tier: tier)
        guard !Task.isCancelled else { return nil }
        ThumbnailCache.shared.validateExternalFile(url: url, modified: modified, size: size)
        return result
    }

    private func renderThumbnail(tier: CGFloat) async -> NSImage? {
        switch kind {
        case .image: return await ImageLoader.loadImageAsync(at: url, maxPixelSize: tier)
        case .video: return await VideoThumbnailGenerator.image(at: url, maxPixelSize: tier)
        case .audio: return await AudioThumbnailGenerator.image(at: url, maxPixelSize: tier)
        case .document: return await DocumentThumbnailGenerator.image(at: url, maxPixelSize: tier)
        case .webLink: return nil
        case nil: return await DocumentThumbnailGenerator.image(at: url, maxPixelSize: tier, allowOtherFiles: true)
        }
    }
}

struct DiskThumbnail: View {
    let item: DiskItem
    let compact: Bool
    @State private var image: NSImage?

    var body: some View {
        Group {
            if item.directory {
                Image(systemName: "folder.fill").resizable().scaledToFit()
                    .foregroundStyle(.cyan.gradient)
                    .frame(width: compact ? 24 : 84)
            } else if let image {
                Image(nsImage: image).resizable().scaledToFit()
                    .accessibilityIdentifier("diskCover-" + item.name)
            } else {
                Image(nsImage: NSWorkspace.shared.icon(for: UTType(filenameExtension: item.url.pathExtension) ?? .data))
                    .resizable().scaledToFit().frame(width: compact ? 28 : 64)
            }
        }
        .task(id: item) {
            image = nil
            let result = await item.thumbnail(tier: compact ? ThumbnailPixelTiers.small : ThumbnailPixelTiers.medium)
            if !Task.isCancelled { image = result }
        }
        .onDisappear { image = nil }
    }
}

struct DiskTile: View {
    let item: DiskItem
    let selected: Bool
    let height: CGFloat

    var body: some View {
        VStack(spacing: 7) {
            DiskThumbnail(item: item, compact: false)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(Spacing.xsPlus)
                .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
                .overlay(alignment: .bottomLeading) {
                    if item.kind == .video || item.kind == .audio {
                        Image(systemName: item.kind == .video ? "play.fill" : "waveform")
                            .font(Typography.caption).foregroundStyle(.white).padding(Spacing.xsPlus)
                            .background(.black.opacity(0.65), in: Circle()).padding(Spacing.xsPlus)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2)
                }
                .frame(height: height)
            Text(verbatim: item.name)
                .lineLimit(1).truncationMode(.middle)
                .padding(.horizontal, Spacing.xs).padding(.vertical, Spacing.xxs)
                .foregroundStyle(selected ? Color.white : Surface.textPrimary)
                .background(selected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 4))
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: item.name))
        .accessibilityIdentifier("diskTile-" + item.name)
        .help(item.name)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }
}
