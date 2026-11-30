import SwiftUI
import AppKit

struct PhotosSidebar: View {
    private enum DropTarget: Hashable {
        case album(UUID)
        case tag(UUID)
    }

    @Binding var selection: SidebarSelection?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @SceneStorage("photosSidebar.browseExpanded") private var isBrowseExpanded = true
    @SceneStorage("photosSidebar.organizeExpanded") private var isOrganizeExpanded = true
    @SceneStorage("photosSidebar.smartFoldersExpanded") private var isSmartFoldersExpanded = true
    // The task-oriented collections remain immediately available. Albums are
    // also the primary navigation hierarchy, while the usually shorter tag
    // list starts collapsed to keep the first-run sidebar scannable at common
    // notebook heights. Both choices remain per-window and user-controlled.
    @SceneStorage("photosSidebar.albumsExpanded") private var isAlbumsExpanded = true
    @SceneStorage("photosSidebar.tagsExpanded") private var isTagsExpanded = false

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
    @State private var activeDropTarget: DropTarget?
    @State private var expandedAlbumFolderIDs: Set<UUID> = []

    var body: some View {
        List(selection: $selection) {
            Section(isExpanded: $isBrowseExpanded) {
                row(String(localized: "sidebarAllMedia", defaultValue: "全部素材"), systemImage: "square.stack.3d.up", count: stats.inLibraryCount, tag: .all)
                    .accessibilityIdentifier("sidebar-allPhotos")
                row(Copy.sidebarRecent7Days, systemImage: "clock.arrow.circlepath", count: stats.recent7DaysCount, tag: .recent7Days)
                row(Copy.sidebarLargeFiles, systemImage: "externaldrive", count: stats.largeFilesCount, tag: .largeFiles)
            } header: {
                PhotosSidebarSectionHeader(Copy.sidebarSectionBrowse)
            }

            Section {
                row(LibraryMediaKind.image.sidebarTitle, systemImage: "photo", count: stats.imageCount, tag: .media(.image))
                    .accessibilityIdentifier("sidebar-media-image")
                row(LibraryMediaKind.video.sidebarTitle, systemImage: "film", count: stats.videoCount, tag: .media(.video))
                    .accessibilityIdentifier("sidebar-media-video")
                row(LibraryMediaKind.audio.sidebarTitle, systemImage: "waveform", count: stats.audioCount, tag: .media(.audio))
                    .accessibilityIdentifier("sidebar-media-audio")
                row(LibraryMediaKind.document.sidebarTitle, systemImage: "doc.text", count: stats.documentCount, tag: .media(.document))
                    .accessibilityIdentifier("sidebar-media-document")
            } header: {
                PhotosSidebarSectionHeader(String(localized: "sidebarMediaTypes", defaultValue: "文件类型"))
            }

            Section(isExpanded: $isOrganizeExpanded) {
                row(Copy.sidebarUnfiled, systemImage: "tray", count: stats.unfiledCount, tag: .unfiled)
                    .accessibilityIdentifier("sidebar-unfiled")
                row(Copy.sidebarDuplicates, systemImage: "doc.on.doc", count: stats.duplicatePhotoCount, tag: .duplicates)
                    .accessibilityIdentifier("sidebar-duplicates")
                row(Copy.sidebarSectionRecycleBin, systemImage: "trash", count: stats.trashedCount, tag: .recentlyDeleted)
                    .accessibilityIdentifier("sidebar-recycleBin")
                    // Match albums/tags: the recycle bin is also a manageable
                    // sidebar object, so it gets a native context menu. The
                    // action routes through the existing destructive confirm.
                    .contextMenu {
                        Button(role: .destructive) {
                            onEmptyTrash()
                        } label: {
                            Label(Copy.settingsEmptyTrashTitle, systemImage: "trash.slash")
                        }
                        .disabled(stats.trashedCount == 0)
                    }
            } header: {
                PhotosSidebarSectionHeader(Copy.sidebarSectionOrganize)
            }

            Section(isExpanded: $isAlbumsExpanded) {
                row(Copy.sidebarAllAlbums, systemImage: "rectangle.stack", count: folders.count, tag: .albums)
                    .accessibilityIdentifier("sidebar-allAlbums")

                albumFolderRows(parentID: nil)
                albumRows(in: nil)
            } header: {
                PhotosSidebarSectionHeader(
                    Copy.sidebarSectionAlbums,
                    roleHint: Copy.sidebarAlbumRoleHint,
                    help: Copy.newAlbum,
                    createAccessibilityIdentifier: "sidebar-add-album",
                    action: onCreateAlbum
                )
            }

            if !smartFolders.isEmpty {
                Section(isExpanded: $isSmartFoldersExpanded) {
                    ForEach(smartFolders) { smartFolder in
                        row(smartFolder.name, systemImage: smartFolder.iconName, count: nil, tag: .smartFolder(smartFolder.id))
                            .accessibilityIdentifier("smartFolder-\(smartFolder.id.uuidString)")
                            // Smart folders are manageable sidebar objects just
                            // like albums and tags, so they get the same native
                            // context menu instead of a create-only row.
                            .contextMenu {
                                Button {
                                    onRenameSmartFolder(smartFolder)
                                } label: {
                                    Label(Copy.renameSmartFolder, systemImage: "pencil")
                                }

                                Button(role: .destructive) {
                                    onDeleteSmartFolder(smartFolder)
                                } label: {
                                    Label(Copy.deleteSmartFolder, systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    PhotosSidebarSectionHeader(Copy.sidebarSectionSmartFolders)
                }
            }

            Section(isExpanded: $isTagsExpanded) {
                row(Copy.sidebarAllTags, systemImage: "tag", count: tags.count, tag: .tags)
                    .accessibilityIdentifier("sidebar-allTags")

                ForEach(tags) { tag in
                    organizationDropRow(
                        row(tag.name, systemImage: "tag", count: activePhotoCountByTagID[tag.id, default: 0], tag: .tag(tag.id)),
                        target: .tag(tag.id),
                        previewCount: { tagDropPreviewCount(tag) },
                        onDrop: { onDropToTag($0, tag) }
                    )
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
            } header: {
                PhotosSidebarSectionHeader(
                    Copy.sidebarSectionTags,
                    roleHint: Copy.sidebarTagRoleHint,
                    help: Copy.newTag,
                    createAccessibilityIdentifier: "sidebar-add-tag",
                    action: onCreateTag
                )
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(SidebarSelectionHighlightSuppression())
        .tint(SidebarAccent.color)
        .accentColor(SidebarAccent.color)
    }

    private func albumFolderRows(parentID: UUID?) -> AnyView {
        AnyView(ForEach(albumFolderState.folders(in: parentID)) { albumFolder in
            DisclosureGroup(isExpanded: expansionBinding(for: albumFolder.id)) {
                albumFolderRows(parentID: albumFolder.id)
                albumRows(in: albumFolder.id)
            } label: {
                Label(albumFolder.name, systemImage: "folder.fill")
                    .font(Typography.body.weight(.medium))
                    .lineLimit(1)
                    .help(albumFolderState.displayPath(for: albumFolder))
            }
            .accessibilityIdentifier("albumFolder-\(albumFolder.id.uuidString)")
        })
    }

    @ViewBuilder
    private func albumRows(in albumFolderID: UUID?) -> some View {
        ForEach(folders.filter { $0.parentID == nil && albumFolderState.albumFolderID(for: $0.id) == albumFolderID }) { folder in
            projectRow(folder, ancestors: [])
        }
    }

    private func projectRow(_ folder: Folder, ancestors: Set<UUID>) -> AnyView {
        let path = ancestors.union([folder.id])
        let children = folders.filter { $0.parentID == folder.id && !path.contains($0.id) }
        return AnyView(Group {
            if children.isEmpty {
                projectLabel(folder)
            } else {
                DisclosureGroup(isExpanded: expansionBinding(for: folder.id)) {
                    ForEach(children) { child in
                        projectRow(child, ancestors: path)
                    }
                } label: {
                    projectLabel(folder)
                }
            }
        })
    }

    private func projectLabel(_ folder: Folder) -> some View {
        organizationDropRow(
            row(folder.name, systemImage: "folder", count: albumCount(folder.id), tag: .folder(folder.id)),
            target: .album(folder.id),
            previewCount: { albumDropPreviewCount(folder) },
            onDrop: { onDropToAlbum($0, folder) }
        )
        .contextMenu {
            Button {
                expandedAlbumFolderIDs.insert(folder.id)
                onCreateChildAlbum(folder)
            } label: {
                Label("新建子项目", systemImage: "folder.badge.plus")
            }
            Menu("移动项目至") {
                Button("顶层") { onMoveAlbum(folder, nil) }
                ForEach(folders.filter { canMove(folder, under: $0) }) { parent in
                    Button(parent.name) {
                        expandedAlbumFolderIDs.insert(parent.id)
                        onMoveAlbum(folder, parent.id)
                    }
                }
            }
            Button { onRenameAlbum(folder) } label: {
                Label(Copy.renameAlbum, systemImage: "pencil")
            }
            Button(role: .destructive) { onDeleteAlbum(folder) } label: {
                Label(Copy.deleteAlbum, systemImage: "trash")
            }
        }
    }

    private func canMove(_ folder: Folder, under candidate: Folder) -> Bool {
        var current: UUID? = candidate.id
        var visited: Set<UUID> = []
        while let id = current {
            guard visited.insert(id).inserted, id != folder.id else { return false }
            current = folders.first(where: { $0.id == id })?.parentID
        }
        return true
    }

    private func expansionBinding(for id: UUID) -> Binding<Bool> {
        Binding(
            get: { expandedAlbumFolderIDs.contains(id) },
            set: { isExpanded in
                if isExpanded {
                    expandedAlbumFolderIDs.insert(id)
                } else {
                    expandedAlbumFolderIDs.remove(id)
                }
            }
        )
    }

    private func organizationDropRow<Content: View>(
        _ content: Content,
        target: DropTarget,
        previewCount: @escaping () -> Int,
        onDrop: @escaping ([URL]) -> Bool
    ) -> some View {
        content
            .dropDestination(for: URL.self) { urls, _ in
                let accepted = onDrop(urls)
                activeDropTarget = nil
                return accepted
            } isTargeted: { isTargeted in
                activeDropTarget = isTargeted ? target : nil
            }
            .background {
                if activeDropTarget == target {
                    RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                        .fill(.tint.opacity(0.16))
                        .overlay {
                            RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                                .strokeBorder(.tint, lineWidth: 1)
                        }
                        .padding(.horizontal, Spacing.xxs)
                }
            }
            .overlay(alignment: .trailing) {
                if activeDropTarget == target {
                    organizationDropPreview(previewCount())
                        .padding(.trailing, Spacing.sm)
                }
            }
            .animation(
                Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
                value: activeDropTarget
            )
    }

    @ViewBuilder
    private func organizationDropPreview(_ count: Int) -> some View {
        if count > 0 {
            Text(Copy.dropPreviewApply(count))
                .font(Typography.caption)
                .foregroundStyle(.tint)
                .lineLimit(1)
                .accessibilityHidden(true)
        } else {
            Text(Copy.dropPreviewNoChange)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityHidden(true)
        }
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
                subtitle: subtitle,
                isSelected: selection == tag
            )
            .background {
                if selection == tag {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(SidebarAccent.selection)
                        .padding(.horizontal, -8)
                        .padding(.vertical, -5)
                }
            }
        }
    }

    private func rowContent(
        _ title: String,
        systemImage: String,
        count: Int?,
        subtitle: String?,
        isSelected: Bool
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            Label {
                sidebarRowTitle(title, subtitle: subtitle)
            } icon: {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
                    .imageScale(.medium)
                    .frame(width: 18)
            }
            .labelStyle(.titleAndIcon)

            Spacer(minLength: Spacing.sm)

            if let count {
                Text(count, format: .number)
                    .font(Typography.sidebarCount)
                    .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Surface.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .font(Typography.callout)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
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
                    .font(Typography.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } else {
            Text(title)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(title)
        }
    }
}

private struct PhotosSidebarSectionHeader: View {
    @State private var isHovered = false
    @FocusState private var isCreateFocused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled

    private let title: String
    private let roleHint: String?
    private let help: String?
    private let createAccessibilityIdentifier: String?
    private let action: (() -> Void)?

    init(
        _ title: String,
        roleHint: String? = nil,
        help: String? = nil,
        createAccessibilityIdentifier: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.roleHint = roleHint
        self.help = help
        self.createAccessibilityIdentifier = createAccessibilityIdentifier
        self.action = action
    }

    var body: some View {
        HStack(spacing: Spacing.xsPlus) {
            // Section descriptions help VoiceOver users distinguish albums
            // from tags, but showing them permanently turns compact sidebar
            // navigation into a second explanatory column. Keep that context
            // as an accessibility hint and preserve the native one-line
            // header rhythm for sighted navigation.
            Text(title)
                .font(Typography.sidebarSectionHeader)
                .foregroundStyle(.secondary)
                .textCase(nil)
                .accessibilityHint(roleHint ?? "")
            .contentShape(Rectangle())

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
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(.primary.opacity(isHovered ? 0.10 : 0))
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .focusable()
                .focused($isCreateFocused)
                // The add affordance stays quiet for pointer browsing, but
                // must be visible and reachable when VoiceOver is active.
                // Disabling hit testing while hidden also prevents an
                // invisible click target from competing with the section
                // disclosure control.
                .opacity(isCreateControlVisible ? 1 : 0)
                .allowsHitTesting(isCreateControlVisible)
                .accessibilityHidden(!isCreateControlVisible)
                .help(help ?? title)
                .accessibilityLabel(help ?? title)
                .accessibilityIdentifier(createAccessibilityIdentifier ?? "")
            }
        }
        .frame(minHeight: LayoutMetrics.sidebarSectionHeaderMinHeight)
        .padding(.trailing, action == nil ? 0 : Spacing.sm)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    private var isCreateControlVisible: Bool {
        isHovered || isCreateFocused || isVoiceOverEnabled
    }
}

/// A warm sidebar accent that stays legible in either system appearance.
private enum SidebarAccent {
    static let selection = Color(red: 0.67, green: 0.29, blue: 0.18)
    static let color = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.90, green: 0.55, blue: 0.40, alpha: 1)
            : NSColor(srgbRed: 0.67, green: 0.29, blue: 0.18, alpha: 1)
    })
}

/// Keep the sidebar's native selection and keyboard behavior while allowing
/// its orange selection treatment to be the only painted highlight.
private struct SidebarSelectionHighlightSuppression: NSViewRepresentable {
    func makeNSView(context: Context) -> SidebarSelectionHighlightObserver {
        SidebarSelectionHighlightObserver()
    }
    func updateNSView(_ view: SidebarSelectionHighlightObserver, context: Context) {
        view.scheduleUpdate()
    }
    static func dismantleNSView(_ view: SidebarSelectionHighlightObserver, coordinator: ()) {
        view.restoreHighlight()
    }
}

private final class SidebarSelectionHighlightObserver: NSView {
    private weak var outlineView: NSOutlineView?
    private var originalHighlightStyle: NSTableView.SelectionHighlightStyle?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { restoreHighlight() }
        else { scheduleUpdate() }
    }

    func scheduleUpdate() {
        DispatchQueue.main.async { [weak self] in self?.updateHighlight() }
    }

    private func updateHighlight() {
        // The representable is a background of this List. Search its nearest
        // hosting ancestors first, and never search the entire window.
        var ancestor = superview
        for _ in 0..<5 {
            guard let host = ancestor else { break }
            if let outline = findOutline(in: host) {
                if outlineView !== outline {
                    restoreHighlight()
                    outlineView = outline
                    originalHighlightStyle = outline.selectionHighlightStyle
                }
                outline.selectionHighlightStyle = .none
                return
            }
            ancestor = host.superview
        }
    }

    private func findOutline(in view: NSView) -> NSOutlineView? {
        if let outline = view as? NSOutlineView { return outline }
        for child in view.subviews {
            if let result = findOutline(in: child) { return result }
        }
        return nil
    }

    func restoreHighlight() {
        if let outlineView, let originalHighlightStyle {
            outlineView.selectionHighlightStyle = originalHighlightStyle
        }
        outlineView = nil
        originalHighlightStyle = nil
    }
}
