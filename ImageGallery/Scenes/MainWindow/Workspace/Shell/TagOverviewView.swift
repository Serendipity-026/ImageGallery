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
        static let minimumTagButtonWidth: CGFloat = 152
        static let maximumTagButtonWidth: CGFloat = 196
    }

    let tags: [Tag]
    let activePhotoCountByTagID: [UUID: Int]
    let onOpenTag: (UUID) -> Void
    let onCreateTag: () -> Void
    let onRenameTag: (Tag) -> Void
    let onDeleteTag: (Tag) -> Void
    let onMergeTag: (Tag, Tag) -> Void
    let searchText: String
    let onClearSearch: () -> Void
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
        GeometryReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CollectionOverviewLayout.sectionSpacing) {
                if matchingTags.isEmpty {
                    let isSearching = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    EmptyStateView(
                        icon: "tag",
                        title: !isSearching
                            ? Copy.Library.tagOverviewEmptyTitle
                            : Copy.Library.tagOverviewNoResults,
                        subtitle: !isSearching
                            ? Copy.Library.tagOverviewEmptyMessage
                            : Copy.Feedback.hintSearchOther,

                        primaryAction: !isSearching
                            ? .init(label: Copy.Navigation.newTag, systemImage: "plus", onTap: onCreateTag)
                            : .init(label: Copy.Feedback.clearSearch, systemImage: IconNames.xmarkCircle, onTap: onClearSearch)
                    )
                    .frame(
                        maxWidth: .infinity,
                        minHeight: CollectionOverviewLayout.emptyStateMinimumHeight
                    )
                    .accessibilityIdentifier("tagOverviewEmpty")
                } else {
                    tagSection(Copy.Library.tagOverviewFrequent, tags: usedTags)
                    if !unusedTags.isEmpty {
                        tagSection(Copy.Library.tagOverviewUnused, tags: unusedTags, isUnused: true)
                    }
                }
            }
            .padding(CollectionOverviewLayout.contentInset)
            .frame(maxWidth: .infinity, minHeight: matchingTags.isEmpty ? proxy.size.height : 0,
                   alignment: matchingTags.isEmpty ? .center : .topLeading)
        }
        }
        .accessibilityIdentifier("tagOverview")
        .sheet(item: $mergeSource) { source in
            TagMergeSheet(
                source: source,
                destinations: tags.filter { $0.id != source.id },
                onMerge: { destination in onMergeTag(source, destination) }
            )
        }
    }

    @ViewBuilder
    private func tagSection(_ title: String, tags: [Tag], isUnused: Bool = false) -> some View {
        if !tags.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(title)
                    .font(Typography.panelSectionTitle)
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
                    .foregroundStyle(isUnused ? Surface.textTertiary : Surface.activeControl)
                Text(tag.name)
                    .font(Typography.panelAction)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
                Text(activePhotoCountByTagID[tag.id, default: 0], format: .number)
                    .font(Typography.captionMono)
                    .fixedSize()
                    .foregroundStyle(Surface.textSecondary)
            }
            .frame(minHeight: LayoutMetrics.compactControlHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .sheetSecondaryActionStyle()
        .help(tag.name)
        .contextMenu {
            Button { onRenameTag(tag) } label: { Label(Copy.Navigation.renameTag, systemImage: "pencil") }
            if tags.count > 1 {
                Button { mergeSource = tag } label: {
                    Label(Copy.Library.tagMergeInto, systemImage: "arrow.triangle.merge")
                }
            }
            Button(role: .destructive) { onDeleteTag(tag) } label: { Label(Copy.Navigation.deleteTag, systemImage: "trash") }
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
        AppDialog(title: Copy.Library.tagMergeTitle, message: Copy.Library.tagMergeMessage(source.name)) {
            Picker(Copy.Library.tagMergeDestination, selection: $destinationID) {
                Text(Copy.Library.tagMergeChoose).tag(UUID?.none)
                ForEach(destinations) { tag in
                    Text(tag.name).tag(Optional(tag.id))
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Library.tagMergeConfirm, role: .destructive) {
                guard let destinationID,
                      let destination = destinations.first(where: { $0.id == destinationID }) else { return }
                onMerge(destination)
                dismiss()
            }
            .sheetDestructiveActionStyle()
            .disabled(destinationID == nil)
        }
    }
}
