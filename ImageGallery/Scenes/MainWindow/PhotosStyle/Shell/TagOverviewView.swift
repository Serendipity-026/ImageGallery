//
//  TagOverviewView.swift
//  ImageGallery
//

import SwiftUI

/// A focused management surface for tags. The sidebar remains the fastest
/// way to enter a tag, while this overview makes the collection's vocabulary
/// visible, searchable, and safe to tidy up.
struct TagOverviewView: View {
    private enum Layout {
        /// Tags are short navigational vocabulary, so they should remain
        /// compact controls instead of inheriting the larger album-card grid.
        /// A bounded adaptive width still lets long localized names wrap into
        /// another column naturally on wider windows.
        static let minimumTagButtonWidth: CGFloat = 118
        static let maximumTagButtonWidth: CGFloat = 196
    }

    let tags: [Tag]
    let activePhotoCountByTagID: [UUID: Int]
    let onOpenTag: (UUID) -> Void
    let onCreateTag: () -> Void
    let onRenameTag: (Tag) -> Void
    let onDeleteTag: (Tag) -> Void
    let onMergeTag: (Tag, Tag) -> Void
    @State private var searchText = ""
    @State private var isSearchFocused = false
    @State private var mergeSource: Tag?

    private var matchingTags: [Tag] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = query.isEmpty ? tags : tags.filter { $0.name.localizedCaseInsensitiveContains(query) }
        return source.sorted {
            let lhsCount = activePhotoCountByTagID[$0.id, default: 0]
            let rhsCount = activePhotoCountByTagID[$1.id, default: 0]
            if lhsCount != rhsCount { return lhsCount > rhsCount }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private var usedTags: [Tag] { matchingTags.filter { activePhotoCountByTagID[$0.id, default: 0] > 0 } }
    private var unusedTags: [Tag] { matchingTags.filter { activePhotoCountByTagID[$0.id, default: 0] == 0 } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CollectionOverviewLayout.sectionSpacing) {
                if matchingTags.isEmpty {
                    EmptyStateView(
                        icon: "tag",
                        title: searchText.isEmpty
                            ? Copy.tagOverviewEmptyTitle
                            : Copy.tagOverviewNoResults,
                        subtitle: searchText.isEmpty
                            ? Copy.tagOverviewEmptyMessage
                            : Copy.tagOverviewNoResultsMessage,
                        style: .neutral,
                        primaryAction: searchText.isEmpty
                            ? .init(label: Copy.newTag, systemImage: "plus", onTap: onCreateTag)
                            : nil,
                        useNativeStyle: true
                    )
                    .frame(
                        maxWidth: .infinity,
                        minHeight: CollectionOverviewLayout.emptyStateMinimumHeight
                    )
                    .accessibilityIdentifier("tagOverviewEmpty")
                } else {
                    tagSection(Copy.tagOverviewFrequent, tags: usedTags)
                    if !unusedTags.isEmpty {
                        tagSection(Copy.tagOverviewUnused, tags: unusedTags, isUnused: true)
                    }
                }
            }
            .padding(CollectionOverviewLayout.contentInset)
        }
        .accessibilityIdentifier("tagOverview")
        .toolbar {
            overviewToolbar
        }
        .sheet(item: $mergeSource) { source in
            TagMergeSheet(
                source: source,
                destinations: tags.filter { $0.id != source.id },
                onMerge: { destination in onMergeTag(source, destination) }
            )
        }
    }

    @ToolbarContentBuilder
    private var overviewToolbar: some ToolbarContent {
        let prompt = Copy.tagOverviewSearch
        ToolbarItem(id: "workspace.tagSearch", placement: .primaryAction) {
            ToolbarSearchField(
                text: $searchText,
                isFocused: $isSearchFocused,
                onSubmit: {},
                prompt: prompt,
                identifier: "tagOverviewSearch",
                accessibilityLabel: prompt,
                accessibilityHelp: prompt
            )
        }
        // Same toolbar grammar as the Library and Albums overview: one search
        // field, then one semantic icon cluster.
        PhotosToolbarGroupItem(id: "workspace.tagActions") {
            PhotosToolbarCluster {
                Button(action: onCreateTag) {
                    Label(Copy.newTag, systemImage: "plus")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.newTag)
                .accessibilityLabel(Copy.newTag)
                .accessibilityIdentifier("tagOverviewCreate")
            }
        }
    }

    @ViewBuilder
    private func tagSection(_ title: String, tags: [Tag], isUnused: Bool = false) -> some View {
        if !tags.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(title)
                    .font(Typography.headline)
                LazyVGrid(
                    columns: [GridItem(
                        .adaptive(
                            minimum: Layout.minimumTagButtonWidth,
                            maximum: Layout.maximumTagButtonWidth
                        ),
                        spacing: Spacing.md
                    )],
                    spacing: Spacing.md
                ) {
                    ForEach(tags) { tag in
                        tagCard(tag, isUnused: isUnused)
                    }
                }
            }
        }
    }

    private func tagCard(_ tag: Tag, isUnused: Bool) -> some View {
        Button { onOpenTag(tag.id) } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "tag.fill")
                    .foregroundStyle(isUnused ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
                Text(tag.name)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                Text(activePhotoCountByTagID[tag.id, default: 0], format: .number)
                    .font(Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .frame(minHeight: 24, alignment: .leading)
            .contentShape(Rectangle())
        }
        // Tags are navigational controls, not decorative cards. The native
        // bordered style supplies the same hover, press, focus, and contrast
        // treatment as other macOS controls without adding another custom
        // surface language to the overview.
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help(tag.name)
        .contextMenu {
            Button { onRenameTag(tag) } label: { Label(Copy.renameTag, systemImage: "pencil") }
            if tags.count > 1 {
                Button { mergeSource = tag } label: {
                    Label(Copy.tagMergeInto, systemImage: "arrow.triangle.merge")
                }
            }
            Button(role: .destructive) { onDeleteTag(tag) } label: { Label(Copy.deleteTag, systemImage: "trash") }
        }
        .accessibilityIdentifier("tagCard-\(tag.id.uuidString)")
    }
}

private struct TagMergeSheet: View {
    let source: Tag
    let destinations: [Tag]
    let onMerge: (Tag) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var destinationID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(Copy.tagMergeTitle)
                .font(Typography.title3.weight(.semibold))
            Text(Copy.tagMergeMessage(source.name))
                .font(Typography.subheadline)
                .foregroundStyle(.secondary)
            Picker(Copy.tagMergeDestination, selection: $destinationID) {
                Text(Copy.tagMergeChoose).tag(UUID?.none)
                ForEach(destinations) { tag in
                    Text(tag.name).tag(Optional(tag.id))
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Spacer()
                Button(Copy.cancel) { dismiss() }
                    .sheetSecondaryActionStyle()
                    .keyboardShortcut(.cancelAction)
                Button(
                    Copy.tagMergeConfirm,
                    role: .destructive
                ) {
                    guard let destinationID,
                          let destination = destinations.first(where: { $0.id == destinationID }) else { return }
                    onMerge(destination)
                    dismiss()
                }
                .sheetDestructiveActionStyle()
                .keyboardShortcut(.defaultAction)
                .disabled(destinationID == nil)
            }
        }
        .padding(Spacing.xl)
        .frame(width: 390)
    }
}
