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
                    row("全部", systemImage: "photo.fill", count: stats.inLibraryCount, tag: .all)
                    row("待整理", systemImage: "tray", count: stats.unfiledCount, tag: .unfiled)
                    row("重复图", systemImage: "doc.on.doc", count: stats.duplicatePhotoCount, tag: .duplicates)
                    row("最近 7 天", systemImage: "clock.arrow.circlepath", count: stats.recent7DaysCount, tag: .recent7Days)
                    row("大图 (>5MB)", systemImage: "externaldrive", count: stats.largeFilesCount, tag: .largeFiles)
                    row("最近删除", systemImage: "trash", count: stats.trashedCount, tag: .recentlyDeleted)
                }
            } header: {
                PhotosSidebarSectionHeader("更多项目", isExpanded: $isMoreItemsExpanded)
            }

            if !smartFolders.isEmpty {
                Section {
                    if isSmartFoldersExpanded {
                        ForEach(smartFolders) { smartFolder in
                            row(smartFolder.name, systemImage: smartFolder.iconName, count: nil, tag: .smartFolder(smartFolder.id))
                        }
                    }
                } header: {
                    PhotosSidebarSectionHeader("智能文件夹", isExpanded: $isSmartFoldersExpanded)
                }
            }

            Section {
                if isAlbumsExpanded {
                    row("全部相簿", systemImage: "rectangle.stack", count: folders.count, tag: .albums)

                    ForEach(folders) { folder in
                        row(folder.name, systemImage: "folder", count: PhotoStats.inLibraryCount(folder), tag: .folder(folder.id))
                            .contextMenu {
                                Button {
                                    onRenameAlbum(folder)
                                } label: {
                                    Label("重命名相簿", systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    onDeleteAlbum(folder)
                                } label: {
                                    Label("删除相簿", systemImage: "trash")
                                }
                            }
                    }
                }
            } header: {
                PhotosSidebarSectionHeader("相簿", isExpanded: $isAlbumsExpanded, help: "新建相簿", action: onCreateAlbum)
            }

            Section {
                if isTagsExpanded {
                    row("全部标签", systemImage: "tag", count: tags.count, tag: .tags)

                    ForEach(tags) { tag in
                        row(tag.name, systemImage: "tag", count: PhotoStats.inLibraryCount(tag), tag: .tag(tag.id))
                            .contextMenu {
                                Button {
                                    onRenameTag(tag)
                                } label: {
                                    Label("重命名标签", systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    onDeleteTag(tag)
                                } label: {
                                    Label("删除标签", systemImage: "trash")
                                }
                            }
                    }
                }
            } header: {
                PhotosSidebarSectionHeader("标签", isExpanded: $isTagsExpanded, help: "新建标签", action: onCreateTag)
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
        HStack(spacing: 8) {
            Label {
                sidebarRowTitle(title, subtitle: subtitle)
            } icon: {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .imageScale(.medium)
            }
            .labelStyle(.titleAndIcon)

            Spacer(minLength: 8)

            if let count {
                Text(count, format: .number)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .font(.callout)
        .lineLimit(1)
        .frame(minHeight: 22, alignment: .center)
    }

    @ViewBuilder
    private func sidebarRowTitle(_ title: String, subtitle: String?) -> some View {
        if let subtitle {
            VStack(alignment: .leading, spacing: 1) {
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
    private let help: String?
    private let action: (() -> Void)?

    init(
        _ title: String,
        isExpanded: Binding<Bool>,
        help: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self._isExpanded = isExpanded
        self.title = title
        self.help = help
        self.action = action
    }

    var body: some View {
        HStack(spacing: 6) {
            Button {
                withAnimation(.easeInOut(duration: 0.12)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isHovered ? .secondary : .tertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))

                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 6)

            if let action {
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 19, height: 19)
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
        .frame(minHeight: 21)
        .padding(.trailing, action == nil ? 0 : 8)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}
