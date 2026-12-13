//
//  PhotoInfoInspectorRows.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  Panel layout follows the shared ImageGallery inspector components.

import SwiftUI

/// Section containers and row builders for the viewer's right-side inspector.
/// Split from the view so the metadata layout can be read without the body.
extension PhotoInfoInspectorView {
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
            InspectorReadout(value: value, maximumLines: maximumLines)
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

    @ViewBuilder
    func colorSwatchRow(for photo: Photo) -> some View {
        let current = photo.colorLabel ?? "none"
        inspectorChoiceRow(label: String(localized: "colorLabel", defaultValue: "色标")) {
            ChoiceFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                ForEach(PhotoColorLabelPresentation.labels) { label in
                    let value = label.value ?? "none"
                    let isSelected = current == value
                    ColorLabelSwatchButton(
                        label: label,
                        isSelected: isSelected,
                        identifier: "photoInfoColor-\(value)"
                    ) {
                        onSetColorLabel(photo, isSelected ? nil : label.value)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("photoInfoColorLabel")
        }
    }

    @ViewBuilder
    func tagChips(for photo: Photo) -> some View {
        let selectedIDs = Set(photo.tags.map(\.id))
        inspectorChoiceRow(label: Copy.inspectorLabelTags) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if tags.isEmpty {
                    Text(Copy.emptyNoTags)
                        .font(Typography.panelSupporting)
                        .foregroundStyle(Surface.textSecondary)
                } else {
                    ChoiceFlowLayout(spacing: Spacing.xs, lineSpacing: Spacing.xsPlus) {
                        ForEach(visibleInspectorTags(selectedIDs: selectedIDs)) { tag in
                            let contains = selectedIDs.contains(tag.id)
                            ChoiceChip(
                                title: "#\(tag.name)",
                                isSelected: contains,
                                identifier: "photoInfoTag-\(tag.id.uuidString)",
                                wrapsText: true
                            ) {
                                onSetTagMembership(photo, tag, !contains)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("photoInfoTags")
                    if tags.count > 8 {
                        InspectorTagExpansionButton(isExpanded: showAllInspectorTags) {
                            showAllInspectorTags.toggle()
                        }
                    }
                }
            }
        }
    }

    func visibleInspectorTags(selectedIDs: Set<UUID>) -> [Tag] {
        let sorted = tags.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard !showAllInspectorTags else { return sorted }
        let selected = sorted.filter { selectedIDs.contains($0.id) }
        let others = sorted.filter { !selectedIDs.contains($0.id) }
        return selected + others.prefix(max(0, 8 - selected.count))
    }

    func inspectorChoiceRow<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
                .padding(.top, Spacing.xxs)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    func albumMenu(for photo: Photo) -> some View {
        let paths = InspectorProjectPaths(folders: albums)
        return inspectorControlRow(label: Copy.sidebarSectionAlbums) {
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
                    .foregroundStyle(Surface.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .menuStyle(.borderlessButton)
            .help(albumSummary)
            .accessibilityLabel(Copy.sidebarSectionAlbums)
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
