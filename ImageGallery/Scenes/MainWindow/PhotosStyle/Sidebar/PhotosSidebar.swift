import SwiftUI

struct PhotosSidebar: View {
    @Binding var selection: SidebarSelection?

    @SceneStorage("photosSidebar.moreItemsExpanded") private var isMoreItemsExpanded = true
    @SceneStorage("photosSidebar.smartFoldersExpanded") private var isSmartFoldersExpanded = true
    @SceneStorage("photosSidebar.albumsExpanded") private var isAlbumsExpanded = true
    @SceneStorage("photosSidebar.tagsExpanded") private var isTagsExpanded = true

    let stats: PhotoStatsSnapshot
    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    let onCreateAlbum: () -> Void
    let onCreateTag: () -> Void
    let onRenameAlbum: (Folder) -> Void
    let onRenameTag: (Tag) -> Void
    let onDeleteAlbum: (Folder) -> Void
    let onDeleteTag: (Tag) -> Void

    var body: some View {
        List(selection: $selection) {
            Section {
                if isMoreItemsExpanded {
                    row(Copy.sidebarAll, systemImage: "photo.fill", count: stats.inLibraryCount, tag: .all)
                    row(Copy.sidebarUnfiled, systemImage: "tray", count: stats.unfiledCount, tag: .unfiled)
                    row(Copy.sidebarDuplicates, systemImage: "doc.on.doc", count: stats.duplicatePhotoCount, tag: .duplicates)
                    row(Copy.sidebarRecent7Days, systemImage: "clock.arrow.circlepath", count: stats.recent7DaysCount, tag: .recent7Days)
                    row(Copy.sidebarLargeFiles, systemImage: "externaldrive", count: stats.largeFilesCount, tag: .largeFiles)
                    row(Copy.sidebarSectionRecycleBin, systemImage: "trash", count: stats.trashedCount, tag: .recentlyDeleted)
                        .accessibilityIdentifier("sidebar-recycleBin")
                }
            } header: {
                PhotosSidebarSectionHeader(
                    Copy.sidebarLibrary,
                    accessibilityIdentifier: "sidebar-section-library",
                    isExpanded: $isMoreItemsExpanded
                )
            }

            if !smartFolders.isEmpty {
                Section {
                    if isSmartFoldersExpanded {
                        ForEach(smartFolders) { smartFolder in
                            row(smartFolder.name, systemImage: smartFolder.iconName, count: nil, tag: .smartFolder(smartFolder.id))
                        }
                    }
                } header: {
                    PhotosSidebarSectionHeader(
                        Copy.sidebarSectionSmartFolders,
                        accessibilityIdentifier: "sidebar-section-smartFolders",
                        isExpanded: $isSmartFoldersExpanded
                    )
                }
            }

            Section {
                if isAlbumsExpanded {
                    row(Copy.sidebarAllAlbums, systemImage: "rectangle.stack", count: folders.count, tag: .albums)

                    ForEach(folders) { folder in
                        row(folder.name, systemImage: "folder", count: PhotoStats.inLibraryCount(folder), tag: .folder(folder.id))
                            .contextMenu {
                                Button {
                                    onRenameAlbum(folder)
                                } label: {
                                    Label(Copy.renameAlbum, systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    onDeleteAlbum(folder)
                                } label: {
                                    Label(Copy.deleteAlbum, systemImage: "trash")
                                }
                            }
                    }
                }
            } header: {
                PhotosSidebarSectionHeader(
                    Copy.sidebarSectionAlbums,
                    accessibilityIdentifier: "sidebar-section-albums",
                    isExpanded: $isAlbumsExpanded,
                    help: Copy.newAlbum,
                    action: onCreateAlbum
                )
            }

            Section {
                if isTagsExpanded {
                    row(Copy.sidebarAllTags, systemImage: "tag", count: tags.count, tag: .tags)

                    ForEach(tags) { tag in
                        row(tag.name, systemImage: "tag", count: PhotoStats.inLibraryCount(tag), tag: .tag(tag.id))
                            .contextMenu {
                                Button {
                                    onRenameTag(tag)
                                } label: {
                                    Label(Copy.renameTag, systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    onDeleteTag(tag)
                                } label: {
                                    Label(Copy.deleteTag, systemImage: "trash")
                                }
                            }
                    }
                }
            } header: {
                PhotosSidebarSectionHeader(
                    Copy.sidebarSectionTags,
                    accessibilityIdentifier: "sidebar-section-tags",
                    isExpanded: $isTagsExpanded,
                    help: Copy.newTag,
                    action: onCreateTag
                )
            }
        }
        .listStyle(.sidebar)
    }

    private func row(
        _ title: String,
        systemImage: String,
        count: Int?,
        subtitle: String? = nil,
        tag: SidebarSelection
    ) -> some View {
        NavigationLink(value: tag) {
            rowContent(
                title,
                systemImage: systemImage,
                count: count,
                subtitle: subtitle
            )
        }
    }

    private func rowContent(
        _ title: String,
        systemImage: String,
        count: Int?,
        subtitle: String?
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            Label {
                sidebarRowTitle(title, subtitle: subtitle)
            } icon: {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .imageScale(.medium)
            }
            .labelStyle(.titleAndIcon)

            Spacer(minLength: Spacing.sm)

            if let count {
                Text(count, format: .number)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .font(Typography.callout)
        .lineLimit(1)
        .frame(minHeight: LayoutMetrics.sidebarRowMinHeight, alignment: .center)
    }

    @ViewBuilder
    private func sidebarRowTitle(_ title: String, subtitle: String?) -> some View {
        if let subtitle {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } else {
            Text(title)
                .lineLimit(1)
        }
    }
}

private struct PhotosSidebarSectionHeader: View {
    @Binding private var isExpanded: Bool
    @State private var isHovered = false

    private let title: String
    private let accessibilityIdentifier: String
    private let help: String?
    private let action: (() -> Void)?

    init(
        _ title: String,
        accessibilityIdentifier: String,
        isExpanded: Binding<Bool>,
        help: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self._isExpanded = isExpanded
        self.title = title
        self.accessibilityIdentifier = accessibilityIdentifier
        self.help = help
        self.action = action
    }

    var body: some View {
        HStack(spacing: Spacing.xsPlus) {
            Button {
                withAnimation(.easeInOut(duration: 0.12)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "chevron.right")
                        .font(Typography.sectionChevron)
                        .foregroundStyle(isHovered ? .secondary : .tertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))

                    Text(title)
                        .font(Typography.sidebarSectionHeader)
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(accessibilityIdentifier)

            Spacer(minLength: Spacing.xsPlus)

            if let action {
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(Typography.sectionChevron)
                        .foregroundStyle(.primary)
                        .frame(
                            width: LayoutMetrics.sidebarCreateButton,
                            height: LayoutMetrics.sidebarCreateButton
                        )
                        .background {
                            Circle()
                                .fill(.primary.opacity(isHovered ? 0.14 : 0))
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .opacity(isHovered ? 1 : 0)
                .help(help ?? title)
                .accessibilityLabel(help ?? title)
            }
        }
        .frame(minHeight: LayoutMetrics.sidebarSectionHeaderMinHeight)
        .padding(.trailing, action == nil ? 0 : Spacing.sm)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}
