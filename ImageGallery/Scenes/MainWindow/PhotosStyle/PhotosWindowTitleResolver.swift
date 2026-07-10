import Foundation

enum PhotosWindowTitleResolver {
    static func title(
        for selection: SidebarSelection?,
        folders: [Folder],
        tags: [Tag],
        smartFolders: [SmartFolder]
    ) -> String {
        switch selection {
        case nil, .all:
            "全部"
        case .unfiled:
            "待整理"
        case .duplicates:
            "重复图"
        case .recent7Days:
            "最近 7 天"
        case .largeFiles:
            "大图"
        case .recentlyDeleted:
            "最近删除"
        case .folder(let id):
            folders.first(where: { $0.id == id })?.name ?? "相簿"
        case .tag(let id):
            tags.first(where: { $0.id == id })?.name ?? "标签"
        case .smartFolder(let id):
            smartFolders.first(where: { $0.id == id })?.name ?? "智能文件夹"
        }
    }
}
