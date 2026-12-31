import SwiftUI

struct DiskTreeNode: Identifiable {
    let root: DiskFolder
    let path: [String]
    var id: SidebarSelection { .diskFolder(root.id, path) }
    var title: String { path.last ?? root.name }
    var url: URL {
        path.reduce(URL(fileURLWithPath: root.path, isDirectory: true)) { $0.appendingPathComponent($1, isDirectory: true) }
    }
    var symbol: String {
        if path.isEmpty && root.isVolume { return root.path == "/" ? "internaldrive" : "externaldrive" }
        return "folder"
    }
}

@Observable @MainActor
final class DiskTree {
    var expanded: Set<SidebarSelection> = []
    private var children: [SidebarSelection: [String]] = [:]
    private var unavailable: Set<SidebarSelection> = []

    func rows(_ sources: [DiskFolder]) -> [DiskTreeNode] {
        var result: [DiskTreeNode] = []
        func append(_ node: DiskTreeNode) {
            result.append(node)
            guard expanded.contains(node.id) else { return }
            for name in children[node.id] ?? [] {
                append(DiskTreeNode(root: node.root, path: node.path + [name]))
            }
        }
        for source in sources { append(DiskTreeNode(root: source, path: [])) }
        return result
    }

    func reveal(_ selection: SidebarSelection?) {
        guard case let .diskFolder(id, path) = selection else { return }
        for depth in path.indices { expanded.insert(.diskFolder(id, Array(path.prefix(depth)))) }
    }

    func toggle(_ node: DiskTreeNode) {
        if !expanded.insert(node.id).inserted {
            expanded.remove(node.id)
            children[node.id] = nil
            unavailable.remove(node.id)
        }
    }

    func failed(_ node: DiskTreeNode) -> Bool { unavailable.contains(node.id) }

    func watch(_ node: DiskTreeNode) async {
        guard expanded.contains(node.id) else { return }
        do {
            let root = node.root
            let path = node.path
            let access = try await Task.detached(priority: .userInitiated) { try DirectoryAccess.open(root).access }.value
            let directory = access.directory(path)
            let monitor = DiskDirectoryWatch()
            defer { Task { await monitor.stop() } }
            for await _ in await monitor.start(directory, initial: true) {
                let scan = Task.detached(priority: .userInitiated) {
                    try DiskItem.read(directory, root: access.url, directoriesOnly: true).map(\.name)
                }
                let names = try await withTaskCancellationHandler { try await scan.value } onCancel: { scan.cancel() }
                guard !Task.isCancelled else { return }
                unavailable.remove(node.id)
                if children[node.id] != names { children[node.id] = names }
            }
        } catch {
            guard !Task.isCancelled else { return }
            unavailable.insert(node.id)
            children[node.id] = nil
        }
    }
}

extension PhotosSidebar {
    func diskNodeRow(_ node: DiskTreeNode) -> some View {
        let open = diskTree.expanded.contains(node.id)
        return HStack(spacing: 0) {
            Button { diskTree.toggle(node) } label: {
                Image(systemName: open ? "chevron.down" : "chevron.right")
                    .font(Typography.sectionChevron)
                    .foregroundStyle(Surface.textSecondary).frame(width: 18, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel((open ? Copy.Library.diskTreeCollapse : Copy.Library.diskTreeExpand) + node.title)
            .accessibilityIdentifier("diskDisclosure-" + node.title)
            row(node.title, systemImage: node.symbol, count: nil, tag: node.id)
                .help(node.url.path)
                .accessibilityIdentifier(node.root.isVolume && node.path.isEmpty ? "diskVolume-" + node.root.path : "diskDirectory-" + node.title)
            if open && diskTree.failed(node) {
                Button { authorize(node) } label: { Image(systemName: "lock") }
                    .buttonStyle(.plain).help(Copy.Library.diskTreeAuthorizeFolderHelp)
            }
        }
        .padding(.leading, CGFloat(min(node.path.count, 6)) * 11)
        .contextMenu {
            Button(Copy.Library.diskTreeAuthorizeFolder) { authorize(node) }
            if !node.root.isVolume && node.path.isEmpty {
                Button(Copy.Library.diskTreeRemoveFromSidebar) {
                    if case .diskFolder(let id, _) = selection, id == node.root.id { selectSidebar(.all) }
                    diskFolders.remove(node.root.id)
                }
            }
        }
        .task(id: open ? node.root : nil) { if open { await diskTree.watch(node) } }
    }

    private func authorize(_ node: DiskTreeNode) {
        diskFolders.choose(at: node.url) { selectSidebar(.diskFolder($0)) }
    }
}
