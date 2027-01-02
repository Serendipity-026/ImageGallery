import SwiftUI

struct PhotosSidebar: View {
    enum DropTarget: Hashable {
        case album(UUID)
        case tag(UUID)
    }

    @SceneStorage("sidebar.diskFoldersExpanded") var diskFoldersExpanded = true
    @State var diskTree = DiskTree()
    @Bindable var diskFolders = DiskFolders.shared
    @Binding var selection: SidebarSelection?
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @SceneStorage("photosSidebar.browseExpanded") var isBrowseExpanded = true
    @SceneStorage("photosSidebar.organizeExpanded") var isOrganizeExpanded = true
    @SceneStorage("photosSidebar.smartFoldersExpanded") var isSmartFoldersExpanded = true
    // The task-oriented collections remain immediately available. Albums are
    // also the primary navigation hierarchy, while the usually shorter tag
    // list starts collapsed to keep the first-run sidebar scannable at common
    // notebook heights. Both choices remain per-window and user-controlled.
    @SceneStorage("photosSidebar.albumsExpanded") var isAlbumsExpanded = true
    @SceneStorage("photosSidebar.tagsExpanded") var isTagsExpanded = false

    let stats: PhotoStatsSnapshot
    let folders: [Folder]
    let albumFolderState: AlbumFolderState
    let tags: [Tag]
    let activePhotoCountByTagID: [UUID: Int]
    let smartFolders: [SmartFolder]
    let albumCount: (UUID) -> Int
    let onCreateAlbum: () -> Void
    let onCreateChildAlbum: (Folder) -> Void
    let onMoveAlbum: (Folder, UUID?) -> Void
    let onCreateTag: () -> Void
    let onRenameAlbum: (Folder) -> Void
    let onRenameTag: (Tag) -> Void
    let onDeleteAlbum: (Folder) -> Void
    let onDeleteTag: (Tag) -> Void
    let onRenameSmartFolder: (SmartFolder) -> Void
    let onDeleteSmartFolder: (SmartFolder) -> Void
    let onEmptyTrash: () -> Void
    let onDropToAlbum: ([URL], Folder) -> Bool
    let onDropToTag: ([URL], Tag) -> Bool
    let albumDropPreviewCount: (Folder) -> Int
    let tagDropPreviewCount: (Tag) -> Int
    @State var activeDropTarget: DropTarget?
    @State var expandedAlbumFolderIDs: Set<UUID> = []
    @FocusState private var isSidebarFocused: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: LayoutMetrics.sidebarSectionSpacing) {
                    sidebarSection(
                        title: Copy.Navigation.sidebarSectionBrowse,
                        isExpanded: $isBrowseExpanded
                    ) {
                        row(
                            String(localized: "sidebarAllMedia", defaultValue: "全部素材"),
                            systemImage: "square.stack.3d.up", count: stats.inLibraryCount, tag: .all
                        )
                        .accessibilityIdentifier("sidebar-allPhotos")
                        row(
                            Copy.Navigation.sidebarRecent7Days, systemImage: "clock.arrow.circlepath",
                            count: stats.recent7DaysCount, tag: .recent7Days)
                        row(
                            Copy.Navigation.sidebarLargeFiles, systemImage: "externaldrive",
                            count: stats.largeFilesCount, tag: .largeFiles)
                    }

                    sidebarSection(
                        title: Copy.Library.diskSidebarSectionTitle, isExpanded: $diskFoldersExpanded,
                        help: Copy.Library.diskSidebarAddFolderHelp, createAccessibilityIdentifier: "addDiskFolder",
                        alwaysShowCreate: true,
                        onCreate: {
                            diskFolders.choose { id in
                                diskFoldersExpanded = true
                                selectSidebar(.diskFolder(id))
                            }
                        }
                    ) {
                        ForEach(diskTree.rows(diskHierarchy)) { node in
                            diskNodeRow(node)
                        }
                    }

                    sidebarSection(title: String(localized: "sidebarMediaTypes", defaultValue: "文件类型")) {
                        row(
                            LibraryMediaKind.image.sidebarTitle, systemImage: "photo", count: stats.imageCount,
                            tag: .media(.image)
                        )
                        .accessibilityIdentifier("sidebar-media-image")
                        row(
                            LibraryMediaKind.video.sidebarTitle, systemImage: "film", count: stats.videoCount,
                            tag: .media(.video)
                        )
                        .accessibilityIdentifier("sidebar-media-video")
                        row(
                            LibraryMediaKind.audio.sidebarTitle, systemImage: "waveform", count: stats.audioCount,
                            tag: .media(.audio)
                        )
                        .accessibilityIdentifier("sidebar-media-audio")
                        row(
                            LibraryMediaKind.document.sidebarTitle, systemImage: "doc.text", count: stats.documentCount,
                            tag: .media(.document)
                        )
                        .accessibilityIdentifier("sidebar-media-document")
                        row(
                            LibraryMediaKind.webLink.sidebarTitle, systemImage: "globe", count: stats.webLinkCount,
                            tag: .media(.webLink)
                        )
                        .accessibilityIdentifier("sidebar-media-web")
                    }

                    sidebarSection(
                        title: Copy.Navigation.sidebarSectionOrganize,
                        isExpanded: $isOrganizeExpanded
                    ) {
                        row(
                            Copy.Navigation.sidebarUnfiled, systemImage: "tray", count: stats.unfiledCount,
                            tag: .unfiled
                        )
                        .accessibilityIdentifier("sidebar-unfiled")
                        row(
                            Copy.Navigation.sidebarDuplicates, systemImage: "doc.on.doc",
                            count: stats.duplicatePhotoCount, tag: .duplicates
                        )
                        .accessibilityIdentifier("sidebar-duplicates")
                        row(
                            Copy.Navigation.sidebarSectionRecycleBin, systemImage: "trash", count: stats.trashedCount,
                            tag: .recentlyDeleted
                        )
                        .accessibilityIdentifier("sidebar-recycleBin")
                        // Match albums/tags: the recycle bin is also a manageable
                        // sidebar object, so it gets a native context menu. The
                        // action routes through the existing destructive confirm.
                        .contextMenu {
                            Button(role: .destructive) {
                                onEmptyTrash()
                            } label: {
                                Label(Copy.Import.settingsEmptyTrashTitle, systemImage: "trash.slash")
                            }
                            .disabled(stats.trashedCount == 0)
                        }
                    }

                    sidebarSection(
                        title: Copy.Navigation.sidebarSectionAlbums,
                        isExpanded: $isAlbumsExpanded,
                        roleHint: Copy.Navigation.sidebarAlbumRoleHint,
                        help: Copy.Navigation.newAlbum,
                        createAccessibilityIdentifier: "sidebar-add-album",
                        onCreate: onCreateAlbum
                    ) {
                        row(
                            Copy.Navigation.sidebarAllAlbums, systemImage: "rectangle.stack", count: folders.count,
                            tag: .albums
                        )
                        .accessibilityIdentifier("sidebar-allAlbums")

                        albumFolderRows(parentID: nil)
                        albumRows(in: nil)
                    }

                    if !smartFolders.isEmpty {
                        sidebarSection(
                            title: Copy.Navigation.sidebarSectionSmartFolders,
                            isExpanded: $isSmartFoldersExpanded
                        ) {
                            ForEach(smartFolders) { smartFolder in
                                row(
                                    smartFolder.name, systemImage: smartFolder.iconName, count: nil,
                                    tag: .smartFolder(smartFolder.id)
                                )
                                .accessibilityIdentifier("smartFolder-\(smartFolder.id.uuidString)")
                                // Smart folders are manageable sidebar objects just
                                // like albums and tags, so they get the same native
                                // context menu instead of a create-only row.
                                .contextMenu {
                                    Button {
                                        onRenameSmartFolder(smartFolder)
                                    } label: {
                                        Label(Copy.Navigation.renameSmartFolder, systemImage: "pencil")
                                    }

                                    Button(role: .destructive) {
                                        onDeleteSmartFolder(smartFolder)
                                    } label: {
                                        Label(Copy.Navigation.deleteSmartFolder, systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }

                    sidebarSection(
                        title: Copy.Navigation.sidebarSectionTags,
                        isExpanded: $isTagsExpanded,
                        roleHint: Copy.Navigation.sidebarTagRoleHint,
                        help: Copy.Navigation.newTag,
                        createAccessibilityIdentifier: "sidebar-add-tag",
                        onCreate: onCreateTag
                    ) {
                        row(Copy.Navigation.sidebarAllTags, systemImage: "tag", count: tags.count, tag: .tags)
                            .accessibilityIdentifier("sidebar-allTags")

                        ForEach(tags) { tag in
                            organizationDropRow(
                                row(
                                    tag.name, systemImage: "tag", count: activePhotoCountByTagID[tag.id, default: 0],
                                    tag: .tag(tag.id)),
                                target: .tag(tag.id),
                                previewCount: { tagDropPreviewCount(tag) },
                                onDrop: { onDropToTag($0, tag) }
                            )
                            .contextMenu {
                                Button {
                                    onRenameTag(tag)
                                } label: {
                                    Label(Copy.Navigation.renameTag, systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    onDeleteTag(tag)
                                } label: {
                                    Label(Copy.Navigation.deleteTag, systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Spacing.sm)
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.lg)
            }
            .alert(
                Copy.Library.diskSidebarAddFolderFailedTitle,
                isPresented: Binding(
                    get: { diskFolders.error != nil }, set: { if !$0 { diskFolders.error = nil } }
                )
            ) {
                Button(Copy.Feedback.ok) { diskFolders.error = nil }
            } message: {
                Text(diskFolders.error ?? "")
            }
            .task { await diskFolders.refreshVolumes() }
            .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in
                Task { await diskFolders.refreshVolumes() }
            }
            .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in
                Task { await diskFolders.refreshVolumes() }
            }
            .onChange(of: selection) { _, value in diskTree.reveal(value, in: diskHierarchy) }
            .onAppear { scrollToCurrentSelection(using: proxy) }
            .onChange(of: selection) { _, _ in scrollToCurrentSelection(using: proxy) }
            .modifier(
                SidebarKeyboardNavigation(
                    selection: $selection,
                    order: sidebarKeyboardOrder,
                    focus: $isSidebarFocused
                ))
        }
    }

    func selectSidebar(_ tag: SidebarSelection) {
        selection = tag
        isSidebarFocused = true
    }

    private func scrollToCurrentSelection(using proxy: ScrollViewProxy) {
        guard let selection else { return }
        withAnimation(Animations.resolved(Animations.sidebarTransition, reduceMotion: reduceMotion)) {
            // Keep visible rows stationary. Scroll just enough for keyboard navigation.
            proxy.scrollTo(selection)
        }
    }
}
