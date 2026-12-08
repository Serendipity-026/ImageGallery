//
//  PhotoInfoInspectorRows.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - Viewer-owned trailing inspector stays inside the main window
//   - section header: secondary, semibold caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: Viewer-owned floating-presentation state
//   - I 键 toggle
//
//  分组字段:
//   - 可编辑信息: note
//   - 基础信息: filename / capture date / dimensions / fileSize
//   - 文件位置: fileURL.path / parent folder name (如果有)
//   - 整理: tags / albums / rating are directly actionable
//

import SwiftUI

/// Section containers and row builders for the viewer's right-side inspector.
/// Split from the view so the metadata layout can be read without the body.
extension PhotoInfoInspectorView {
    /// section 容器 — header + rows
    @ViewBuilder
    func inspectorSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
            Text(title)
                .font(Typography.panelGroupTitle)
                .foregroundStyle(Surface.textSecondary)
            content()
        }
    }

    func webSourceRow(label: String, url: URL, identifier: String) -> some View {
        inspectorControlRow(label: label) {
            HStack {
                Link(destination: url) {
                    Text(url.host ?? url.absoluteString)
                        .font(Typography.panelFieldValue)
                        .underline()
                        .foregroundStyle(InkPalette.link)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(minHeight: 24, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .help(url.absoluteString)
                .accessibilityIdentifier(identifier)
                Spacer(minLength: 0)
                Button(Copy.copyAction) { copyToPasteboard(url.absoluteString) }
                    .controlSize(.small)
                    .accessibilityLabel("\(Copy.copyAction) \(label)")
                    .accessibilityIdentifier(identifier + "Copy")
            }
        }
    }

    @ViewBuilder
    func inspectorRow(
        label: String,
        value: String,
        maximumLines: Int = 1
    ) -> some View {
        inspectorControlRow(label: label) {
            Text(value)
                .font(Typography.panelFieldValue)
                .foregroundStyle(Surface.textPrimary)
                .lineLimit(maximumLines)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: maximumLines > 1)
                .textSelection(.enabled)
                .contextMenu {
                    Button(Copy.copyAction) {
                        copyToPasteboard(value)
                    }
                }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value)")
    }

    @ViewBuilder
    func inspectorControlRow<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            content()
        }
    }

    func tagMenu(for photo: Photo) -> some View {
        inspectorControlRow(label: Copy.inspectorLabelTags) {
            Menu {
                if tags.isEmpty {
                    Text(Copy.batchInfoNoItems)
                } else {
                    ForEach(tags) { tag in
                        let contains = photo.tags.contains(where: { $0.id == tag.id })
                        Button {
                            onSetTagMembership(photo, tag, !contains)
                        } label: {
                            Label(tag.name, systemImage: contains ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
            } label: {
                Text(tagSummary(for: photo))
                    .font(Typography.panelFieldValue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .help(tagSummary(for: photo))
            .accessibilityLabel(Copy.inspectorLabelTags)
            .accessibilityValue(tagSummary(for: photo))
            .accessibilityIdentifier("photoInfoTags")
        }
    }

    func albumMenu(for photo: Photo) -> some View {
        let paths = InspectorProjectPaths(folders: albums)
        return inspectorControlRow(label: Copy.addToAlbum) {
            Menu {
                if albums.isEmpty {
                    Text(Copy.batchInfoNoItems)
                } else {
                    ForEach(albums) { album in
                        let contains = albumIDs.contains(album.id)
                        Button {
                            onSetAlbumMembership(photo, album, !contains)
                        } label: {
                            Label(paths.path(for: album), systemImage: contains ? "checkmark.circle.fill" : "circle")
                        }
                    }
                }
            } label: {
                Text(albumSummary)
                    .font(Typography.panelFieldValue)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .help(albumSummary)
            .accessibilityLabel(Copy.addToAlbum)
            .accessibilityValue(albumSummary)
            .accessibilityIdentifier("photoInfoAlbums")
        }
    }

    func ratingMenu(for photo: Photo) -> some View {
        inspectorControlRow(label: Copy.inspectorLabelRating) {
            InspectorRatingControl(rating: photo.rating, identifier: "photoInfoRating") { rating in
                onSetRating(photo, rating)
            }
        }
    }

    func tagSummary(for photo: Photo) -> String {
        let names = photo.tags.map(\.name)
        return names.isEmpty ? Copy.inspectorNoTags : names.joined(separator: ", ")
    }

    var albumSummary: String {
        let paths = InspectorProjectPaths(folders: albums)
        let names = albums.filter { albumIDs.contains($0.id) }.map { paths.path(for: $0) }.sorted()
        if !names.isEmpty { return names.joined(separator: ", ") }
        if !albumNames.isEmpty { return albumNames.joined(separator: ", ") }
        if let fallback = photo?.folder?.name { return fallback }
        return Copy.batchInfoNoneValue
    }

    /// 评分星 — 0-5
    func ratingText(_ rating: Int) -> String {
        guard rating > 0 else { return "—" }
        return String(repeating: "★", count: rating)
    }

    func copyToPasteboard(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}
