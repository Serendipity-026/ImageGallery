import SwiftUI

struct PhotosSidebar: View {
    @Binding var selection: SidebarSelection?

    let stats: PhotoStatsSnapshot
    let folders: [Folder]
    let tags: [Tag]
    let smartFolders: [SmartFolder]
    let retentionDays: Int

    var body: some View {
        List(selection: $selection) {
            Section("更多项目") {
                row("全部", systemImage: "photo.fill", count: stats.inLibraryCount, tag: .all)
                row("待整理", systemImage: "tray", count: stats.unfiledCount, tag: .unfiled)
                row("重复图", systemImage: "doc.on.doc", count: stats.duplicatePhotoCount, tag: .duplicates)
                row("最近 7 天", systemImage: "clock.arrow.circlepath", count: stats.recent7DaysCount, tag: .recent7Days)
                row("大图 (>5MB)", systemImage: "externaldrive", count: stats.largeFilesCount, tag: .largeFiles)
                row("最近删除", systemImage: "trash", count: stats.trashedCount, subtitle: "\(retentionDays) 天后清除", tag: .recentlyDeleted)
            }

            if !smartFolders.isEmpty {
                Section("智能文件夹") {
                    ForEach(smartFolders) { smartFolder in
                        row(smartFolder.name, systemImage: smartFolder.iconName, count: nil, tag: .smartFolder(smartFolder.id))
                    }
                }
            }

            Section("相簿") {
                row("全部相簿", systemImage: "rectangle.stack", count: folders.count, tag: .albums)

                ForEach(folders) { folder in
                    row(folder.name, systemImage: "folder", count: PhotoStats.inLibraryCount(folder), tag: .folder(folder.id))
                }
            }

            Section("标签") {
                row("全部标签", systemImage: "tag", count: tags.count, tag: .tags)

                ForEach(tags) { tag in
                    row(tag.name, systemImage: "tag", count: PhotoStats.inLibraryCount(tag), tag: .tag(tag.id))
                }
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
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if let count {
                Text(count, format: .number)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(minWidth: 28, alignment: .trailing)
            }
        }
        .font(.body)
    }
}
